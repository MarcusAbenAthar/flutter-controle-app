package br.com.marcusaben.controle.photo.vault

import java.io.File

/**
 * Interface fixa de plugin V4 para o módulo :core:photo-vault.
 * Cofre de 4 slots locais (sem janela de 30 min que apaga a prova).
 */
interface PhotoVaultPort {
    fun slotFile(filesDir: File, slot: String?): File

    fun primaryFeedbackFile(filesDir: File, fallbackRelativePath: String): File

    fun slotSummary(filesDir: File): String

    fun deleteAllSlotsAndLegacy(
        filesDir: File,
        feedbackRelativePath: String,
        legacyRelativePath: String,
    )

    fun purgeLegacyUnencrypted(filesDir: File, legacyRelativePath: String)

    fun metadataKey(baseKey: String, slot: String): String

    fun allMetadataKeys(baseKeys: List<String>): List<String>

    fun canBindCycleId(
        captureId: String?,
        cycleId: String?,
        existingCycleId: String?,
    ): Boolean

    fun proofIdForSuspiciousEnded(captureId: String?, generatedId: String?): String
}
