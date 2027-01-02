package br.com.marcusaben.controle.reader.domain

import java.util.Locale
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Motor V3 — política pura do cofre de fotos (4 slots locais,
 * lado maior <= 720 px, JPEG q=55, <= 60 KB/foto, <= 240 KB total).
 * Kotlin/JVM puro (zero dependência de Android).
 */
object PoliticaCofreFotosV3 {

    const val SLOT_OFERTA_UBER: String = "oferta_uber"
    const val SLOT_OFERTA_99: String = "oferta_99"
    const val SLOT_ENCERRADA_SUSPEITA: String = "encerrada_suspeita"
    const val SLOT_DESCARTE_MISSAO: String = "descarte_missao"

    @JvmField
    val SLOTS: List<String> = listOf(
        SLOT_OFERTA_UBER,
        SLOT_OFERTA_99,
        SLOT_ENCERRADA_SUSPEITA,
        SLOT_DESCARTE_MISSAO,
    )

    @JvmField
    val PRIORIDADE_PACOTE: List<String> = listOf(
        SLOT_DESCARTE_MISSAO,
        SLOT_ENCERRADA_SUSPEITA,
        SLOT_OFERTA_99,
        SLOT_OFERTA_UBER,
    )

    const val MAX_FOTOS: Int = 4
    const val MAX_LADO_PX: Int = 720
    const val JPEG_QUALIDADE: Int = 55
    const val MAX_BYTES_FOTO: Int = 60 * 1024
    const val MAX_BYTES_TOTAL: Int = 240 * 1024
    const val LIMITE_PACOTE_CHARS: Int = 195_000
    const val PREFIXO_ID_PROVA: String = "prova-encerrada-"

    @JvmStatic
    fun escolherSlot(pacote: String?, categoriaCaptura: String?): String {
        if (categoriaCaptura == "descarte" || categoriaCaptura == "missao") {
            return SLOT_DESCARTE_MISSAO
        }
        if (categoriaCaptura == "encerrada") {
            return SLOT_ENCERRADA_SUSPEITA
        }
        if (pacote != null && pacote.lowercase(Locale.ROOT).contains("uber")) {
            return SLOT_OFERTA_UBER
        }
        return SLOT_OFERTA_99
    }

    @JvmStatic
    fun slotValido(slot: String?): Boolean = slot != null && slot in SLOTS

    @JvmStatic
    fun idProvaEncerradaSuspeita(captureId: String?, idGerado: String?): String {
        if (!captureId.isNullOrEmpty()) return captureId
        return PREFIXO_ID_PROVA + (idGerado ?: "")
    }

    @JvmStatic
    fun ehIdProvaDeclarado(id: String?): Boolean =
        id != null && id.startsWith(PREFIXO_ID_PROVA) && id.length > PREFIXO_ID_PROVA.length

    @JvmStatic
    fun chaveMetadado(chaveBase: String, slot: String): String =
        "${chaveBase}__slot_$slot"

    @JvmStatic
    fun slotDaDescricao(descricao: String?): String {
        if (descricao == null) return ""
        val inicio = descricao.lastIndexOf("[slot=")
        if (inicio < 0) return ""
        val fim = descricao.indexOf(']', inicio)
        if (fim < 0) return ""
        val slot = descricao.substring(inicio + 6, fim).trim()
        return if (slotValido(slot)) slot else ""
    }

    @JvmStatic
    fun calcularDimensoes(largura: Int, altura: Int): IntArray {
        if (largura <= 0 || altura <= 0) {
            return intArrayOf(1, 1)
        }
        val maior = max(largura, altura)
        if (maior <= MAX_LADO_PX) {
            return intArrayOf(largura, altura)
        }
        val escala = MAX_LADO_PX.toFloat() / maior.toFloat()
        return intArrayOf(
            max(1, (largura * escala).roundToInt()),
            max(1, (altura * escala).roundToInt()),
        )
    }

    @JvmStatic
    fun tamanhoPermitido(bytesFoto: Int, totalAposTroca: Int): Boolean =
        bytesFoto in 1..MAX_BYTES_FOTO && totalAposTroca <= MAX_BYTES_TOTAL
}
