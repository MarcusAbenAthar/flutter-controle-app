package br.com.marcusaben.controle.photo.vault

import br.com.marcusaben.controle.reader.domain.LeitorDecisoes
import br.com.marcusaben.controle.reader.domain.PoliticaCofreFotosV3
import java.io.File
import java.nio.file.Files

/**
 * Implementação Kotlin/JVM pura de [PhotoVaultPort] (4 slots locais, sem expiração de 30 min).
 */
class DefaultPhotoVault : PhotoVaultPort {

    override fun slotFile(filesDir: File, slot: String?): File {
        val safe = if (PoliticaCofreFotosV3.slotValido(slot)) {
            slot!!
        } else {
            PoliticaCofreFotosV3.SLOT_OFERTA_UBER
        }
        return File(filesDir, "feedback/slot_$safe.jpg.enc")
    }

    override fun primaryFeedbackFile(filesDir: File, fallbackRelativePath: String): File {
        for (slot in PoliticaCofreFotosV3.PRIORIDADE_PACOTE) {
            val f = slotFile(filesDir, slot)
            if (f.exists()) return f
        }
        return File(filesDir, fallbackRelativePath)
    }

    override fun slotSummary(filesDir: File): String {
        val b = StringBuilder()
        var total = 0L
        var qtd = 0
        for (slot in PoliticaCofreFotosV3.SLOTS) {
            val f = slotFile(filesDir, slot)
            if (f.exists()) {
                qtd++
                total += f.length()
                if (b.isNotEmpty()) b.append(", ")
                b.append(slot).append('(').append(f.length()).append("B)")
            }
        }
        if (qtd == 0) return "cofre V3 vazio (0/4 slots)"
        return "cofre V3 $qtd/${PoliticaCofreFotosV3.MAX_FOTOS} slots, " +
            "$total/${PoliticaCofreFotosV3.MAX_BYTES_TOTAL}B: $b"
    }

    override fun deleteAllSlotsAndLegacy(
        filesDir: File,
        feedbackRelativePath: String,
        legacyRelativePath: String,
    ) {
        for (slot in PoliticaCofreFotosV3.SLOTS) {
            runCatching { Files.deleteIfExists(slotFile(filesDir, slot).toPath()) }
        }
        runCatching { Files.deleteIfExists(File(filesDir, feedbackRelativePath).toPath()) }
        runCatching { Files.deleteIfExists(File(filesDir, legacyRelativePath).toPath()) }
    }

    override fun purgeLegacyUnencrypted(filesDir: File, legacyRelativePath: String) {
        val legado = File(filesDir, legacyRelativePath)
        if (legado.exists()) {
            runCatching { Files.deleteIfExists(legado.toPath()) }
        }
    }

    override fun metadataKey(baseKey: String, slot: String): String =
        PoliticaCofreFotosV3.chaveMetadado(baseKey, slot)

    override fun allMetadataKeys(baseKeys: List<String>): List<String> = buildList {
        for (slot in PoliticaCofreFotosV3.SLOTS) {
            for (k in baseKeys) {
                add(PoliticaCofreFotosV3.chaveMetadado(k, slot))
            }
        }
    }

    override fun canBindCycleId(
        captureId: String?,
        cycleId: String?,
        existingCycleId: String?,
    ): Boolean {
        if (!LeitorDecisoes.cycleIdReal(cycleId, captureId)) return false
        if (LeitorDecisoes.cycleIdReal(existingCycleId, captureId) && existingCycleId != cycleId) {
            return false
        }
        return true
    }

    override fun proofIdForSuspiciousEnded(captureId: String?, generatedId: String?): String =
        PoliticaCofreFotosV3.idProvaEncerradaSuspeita(captureId, generatedId)
}
