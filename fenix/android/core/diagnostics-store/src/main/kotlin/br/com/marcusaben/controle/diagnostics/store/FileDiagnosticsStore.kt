package br.com.marcusaben.controle.diagnostics.store

import java.io.File
import java.nio.charset.StandardCharsets
import java.nio.file.Files
import java.util.TreeMap
import java.util.regex.Pattern

/**
 * Implementação Kotlin/JVM pura de [DiagnosticsStorePort] baseada em arquivo local.
 */
class FileDiagnosticsStore @JvmOverloads constructor(
    private val maxSnapshots: Int = DIAG_MAX_SNAPSHOTS,
    private val retentionMs: Long = DIAG_RETENCAO_MS,
    private val maxBytes: Int = DIAG_MAX_BYTES,
) : DiagnosticsStorePort {

    override fun readBlocks(file: File): List<String> {
        if (!file.exists()) return emptyList()
        val content = String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8)
        return content.split(RE_BLOCK_SPLIT)
            .map(String::trim)
            .filter(String::isNotEmpty)
    }

    override fun writeBlocks(file: File, blocks: List<String>) {
        Files.write(
            file.toPath(),
            blocks.joinToString("\n\n").toByteArray(StandardCharsets.UTF_8),
        )
    }

    override fun blockTimestampMs(block: String): Long = try {
        val parts = block.split(RE_WHITESPACE)
        parts[1].toLong()
    } catch (_: Exception) {
        0L
    }

    override fun pruneBlocks(blocks: List<String>, nowMs: Long): List<String> {
        val corte = nowMs - retentionMs
        var recentes = blocks.filter { blockTimestampMs(it) >= corte }.toMutableList()
        recentes = pruneQuota(recentes, "[andamento]", 45).toMutableList()
        recentes = pruneQuota(recentes, "[andamento-fraco]", 45).toMutableList()
        recentes = pruneQuota(recentes, "[sem-fase]", 90).toMutableList()
        recentes = pruneQuota(recentes, "[ignorada]", 15).toMutableList()
        while (recentes.size > maxSnapshots) {
            val idx = recentes.indexOfFirst {
                it.contains("[andamento]") ||
                    it.contains("[andamento-fraco]") ||
                    it.contains("[sem-fase]") ||
                    it.contains("[ignorada]")
            }.takeIf { it >= 0 } ?: 0
            recentes.removeAt(idx)
        }
        var total = recentes.sumOf { it.length + 2 }
        while (total > maxBytes && recentes.size > 1) {
            total -= recentes.removeAt(0).length + 2
        }
        return recentes
    }

    override fun pruneBlocksWithStats(blocks: List<String>, nowMs: Long): PruneResult {
        val kept = pruneBlocks(blocks, nowMs)
        val remaining = HashMap<String, Int>()
        for (b in kept) {
            remaining[b] = (remaining[b] ?: 0) + 1
        }
        var discarded = 0
        var startMs = 0L
        var endMs = 0L
        for (b in blocks) {
            val n = remaining[b] ?: 0
            if (n > 0) {
                remaining[b] = n - 1
            } else {
                discarded++
                val q = blockTimestampMs(b)
                if (q > 0L && (startMs == 0L || q < startMs)) startMs = q
                if (q > endMs) endMs = q
            }
        }
        return PruneResult(kept, discarded, startMs, endMs)
    }

    override fun pruneQuota(blocks: List<String>, marker: String, quota: Int): List<String> {
        val total = blocks.count { it.contains(marker) }
        if (total <= quota) return blocks
        var remove = total - quota
        val out = ArrayList<String>(blocks.size - remove)
        for (b in blocks) {
            if (remove > 0 && b.contains(marker)) {
                remove--
                continue
            }
            out.add(b)
        }
        return out
    }

    override fun purgeLegacy(file: File, safeMarker: String): Int = try {
        if (!file.exists()) {
            0
        } else {
            val blocks = readBlocks(file)
            val safe = blocks.filter { it.contains(safeMarker) }
            if (safe.size != blocks.size) {
                writeBlocks(file, safe)
            }
            safe.size
        }
    } catch (_: Throwable) {
        0
    }

    override fun formatCoverageSummary(blocks: List<String>, repeatedCollapsed: Long): String {
        val byPhase = TreeMap<String, Int>()
        for (b in blocks) {
            val m = RE_PHASE.matcher(b)
            if (m.find()) {
                val phase = m.group(1)
                byPhase[phase] = (byPhase[phase] ?: 0) + 1
            }
        }
        return buildString {
            append(blocks.size).append('/').append(maxSnapshots).append(" telas")
            for ((phase, count) in byPhase) {
                append(", ").append(phase).append(' ').append(count)
            }
            append(", repetidas colapsadas ").append(repeatedCollapsed)
        }
    }

    companion object {
        const val DIAG_MAX_SNAPSHOTS: Int = 900
        const val DIAG_RETENCAO_MS: Long = 144L * 60 * 60 * 1000
        const val DIAG_MAX_BYTES: Int = 18 * 1024 * 1024

        private val RE_BLOCK_SPLIT = Regex("(?m)(?=^=== \\d+ )")
        private val RE_WHITESPACE = Regex("\\s+")
        private val RE_PHASE: Pattern = Pattern.compile("\\[([a-z-]+)\\]")
    }
}
