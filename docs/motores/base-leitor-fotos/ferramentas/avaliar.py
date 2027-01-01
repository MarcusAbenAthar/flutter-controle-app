#!/usr/bin/env python3
"""Pontua extracoes do OCR/parser contra labels.jsonl.

Uso: python3 ferramentas/avaliar.py extracoes.jsonl
Cada linha: {"id": ..., "valor_centavos": int|null, "viagem_km": float|null,
             "destino": "confirmado"|"conferir", "motivo": "..."}
Saida: acertos / falhas seguras (conferir com motivo) / valores errados.
"""
import json, pathlib, sys

base = pathlib.Path(__file__).resolve().parent.parent
labels = {json.loads(l)["id"]: json.loads(l)
          for l in (base / "labels.jsonl").read_text().splitlines() if l.strip()}
if len(sys.argv) != 2:
    sys.exit("uso: avaliar.py extracoes.jsonl")
extr = {}
for l in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if l.strip():
        r = json.loads(l)
        extr[r["id"]] = r

acerto = segura = errada = 0
for id_, lab in labels.items():
    e = extr.get(id_)
    if e is None:
        errada += 1
        print(f"{id_}: SEM EXTRACAO (errada)")
        continue
    v = e.get("valor_centavos")
    if v is None:
        if e.get("destino") == "conferir" and e.get("motivo"):
            segura += 1
            print(f"{id_}: falha segura -> conferir ({e['motivo']})")
        else:
            errada += 1
            print(f"{id_}: sem valor e sem motivo nomeado (errada)")
    elif v in lab.get("nao_e_valor_centavos", []):
        errada += 1
        print(f"{id_}: pegou nao-valor {v} (esperado {lab['valor_centavos']}) ERRADA")
    elif v != lab["valor_centavos"]:
        errada += 1
        print(f"{id_}: valor {v} != esperado {lab['valor_centavos']} ERRADA")
    elif e.get("viagem_km") is not None and abs(e["viagem_km"] - lab["viagem_km"]) > 0.05:
        errada += 1
        print(f"{id_}: valor ok, viagem_km {e['viagem_km']} != {lab['viagem_km']} ERRADA")
    else:
        acerto += 1
        print(f"{id_}: acerto")
print(f"\n{acerto} acertos, {segura} falhas seguras, {errada} erradas, "
      f"de {len(labels)} fotos")
sys.exit(0 if errada == 0 and acerto == len(labels) else 1)
