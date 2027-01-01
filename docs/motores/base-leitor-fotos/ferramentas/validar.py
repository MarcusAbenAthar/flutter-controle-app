#!/usr/bin/env python3
"""Confere labels.jsonl x imagens x hashes. Uso: python3 ferramentas/validar.py"""
import hashlib, json, pathlib, sys

base = pathlib.Path(__file__).resolve().parent.parent
erros = []
ids = set()
for n, linha in enumerate((base / "labels.jsonl").read_text().splitlines(), 1):
    r = json.loads(linha)
    if r["id"] in ids:
        erros.append(f"linha {n}: id duplicado {r['id']}")
    ids.add(r["id"])
    p = base / r["imagem"]
    if not p.exists():
        erros.append(f"{r['id']}: imagem ausente {r['imagem']}")
        continue
    if hashlib.sha256(p.read_bytes()).hexdigest() != r["sha256"]:
        erros.append(f"{r['id']}: sha256 divergente")
    if r["valor_centavos"] in r.get("nao_e_valor_centavos", []):
        erros.append(f"{r['id']}: valor esperado tambem esta em nao_e_valor")
    for campo in ("app", "valor_centavos", "viagem_km", "cidade", "uf"):
        if r.get(campo) in (None, ""):
            erros.append(f"{r['id']}: campo obrigatorio vazio: {campo}")
print(f"{len(ids)} registros, {len(erros)} erros")
for e in erros:
    print("ERRO:", e)
sys.exit(1 if erros else 0)
