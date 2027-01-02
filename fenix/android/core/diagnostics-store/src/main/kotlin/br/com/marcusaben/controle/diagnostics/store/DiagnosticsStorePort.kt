package br.com.marcusaben.controle.diagnostics.store

import java.io.File

/**
 * Estatísticas de truncamento após poda (nunca silencioso).
 */
data class PruneResult(
    @JvmField val kept: List<String>,
    @JvmField val discardedCount: Int,
    @JvmField val discardedStartMs: Long,
    @JvmField val discardedEndMs: Long,
)

/**
 * Interface fixa de plugin V4 para o módulo :core:diagnostics-store.
 * Retenção: 900 snapshots / 144h / 18 MiB, sem PII.
 */
interface DiagnosticsStorePort {
    fun readBlocks(file: File): List<String>

    fun writeBlocks(file: File, blocks: List<String>)

    fun blockTimestampMs(block: String): Long

    fun pruneBlocks(blocks: List<String>, nowMs: Long): List<String>

    fun pruneBlocksWithStats(blocks: List<String>, nowMs: Long): PruneResult

    fun pruneQuota(blocks: List<String>, marker: String, quota: Int): List<String>

    fun purgeLegacy(file: File, safeMarker: String): Int

    fun formatCoverageSummary(blocks: List<String>, repeatedCollapsed: Long): String
}
