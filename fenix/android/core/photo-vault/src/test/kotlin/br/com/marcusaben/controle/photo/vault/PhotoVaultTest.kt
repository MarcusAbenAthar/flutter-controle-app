package br.com.marcusaben.controle.photo.vault

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.file.Files

/**
 * Testes unitários JVM Kotlin do Corte 5 (:core:photo-vault).
 */
class PhotoVaultTest {

    @Test
    fun resumoSlotsPrioridadeELimpezaSemJanela30Min() {
        val vault = DefaultPhotoVault()
        val dir = Files.createTempDirectory("photo-vault-test").toFile()
        try {
            assertEquals("cofre V3 vazio (0/4 slots)", vault.slotSummary(dir))

            val f99 = vault.slotFile(dir, "oferta_99")
            f99.parentFile?.mkdirs()
            f99.writeBytes(ByteArray(100))

            val fUber = vault.slotFile(dir, "oferta_uber")
            fUber.writeBytes(ByteArray(50))

            // Prioridade do pacote: oferta_99 vence oferta_uber.
            assertEquals(f99.absolutePath, vault.primaryFeedbackFile(dir, "fallback.enc").absolutePath)
            val summary = vault.slotSummary(dir)
            assertTrue(summary.contains("2/4 slots"))
            assertTrue(summary.contains("150/245760B"))

            // Legado bruto e sempre apagado; slots permanecem.
            val legacy = dir.resolve("legacy.jpg")
            legacy.writeBytes(ByteArray(10))
            vault.purgeLegacyUnencrypted(dir, "legacy.jpg")
            assertFalse(legacy.exists())
            assertTrue(f99.exists())

            vault.deleteAllSlotsAndLegacy(dir, "fallback.enc", "legacy.jpg")
            assertFalse(f99.exists())
            assertFalse(fUber.exists())
            assertEquals("cofre V3 vazio (0/4 slots)", vault.slotSummary(dir))
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun slotInvalidoCaiParaOfertaUberEVinculoCycleIdEhEstrito() {
        val vault = DefaultPhotoVault()
        val dir = Files.createTempDirectory("photo-vault-bind").toFile()
        try {
            assertTrue(vault.slotFile(dir, "slot-desconhecido").name.contains("oferta_uber"))
            assertTrue(vault.canBindCycleId("cap-1", "ciclo-1", ""))
            assertTrue(vault.canBindCycleId("cap-1", "ciclo-1", "ciclo-1"))
            assertFalse(vault.canBindCycleId("cap-1", "cap-1", ""))
            assertFalse(vault.canBindCycleId("cap-1", "ciclo-2", "ciclo-1"))
            assertEquals("prova-encerrada-xyz", vault.proofIdForSuspiciousEnded(null, "xyz"))
            assertEquals("cap-9", vault.proofIdForSuspiciousEnded("cap-9", "xyz"))
        } finally {
            dir.deleteRecursively()
        }
    }
}
