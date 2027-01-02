package br.com.marcusaben.controle.accessibility.control

import br.com.marcusaben.controle.reader.domain.PortaoColetaV3
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 7 (:feature:accessibility-control).
 */
class ControlEngineTest {

    @Test
    fun throttleIsolaPacotesEConsomeRetrySoQuandoAgendado() {
        val c = DefaultControlEngine()
        val pkgUber = "com.ubercab.driver"
        val pkg99 = "com.app99.driver"

        val d1 = c.evaluateGate(pkgUber, "uber|1|Main", false, false, true, 10_000L)
        assertEquals(PortaoColetaV3.Acao.COLETAR_DIRETO, d1.acao)
        c.recordCollected(pkgUber, "uber|1|Main", 10_000L)

        // Evento repetido na mesma janela dentro de 1s -> retry garantido.
        val d2 = c.evaluateGate(pkgUber, "uber|1|Main", false, false, true, 10_200L)
        assertEquals(PortaoColetaV3.Acao.THROTTLE_COM_RETRY, d2.acao)
        c.markRetryScheduled(pkgUber)

        // Retry já consumido -> ignora até janela vencer.
        val d3 = c.evaluateGate(pkgUber, "uber|1|Main", false, false, true, 10_300L)
        assertEquals(PortaoColetaV3.Acao.THROTTLE_IGNORAR, d3.acao)

        // Outro pacote (99) nao e bloqueado pelo throttle da Uber.
        val d99 = c.evaluateGate(pkg99, "99|1|Main", false, false, true, 10_300L)
        assertEquals(PortaoColetaV3.Acao.COLETAR_DIRETO, d99.acao)

        // Sinal forte sempre fura.
        val dForte = c.evaluateGate(pkgUber, "uber|1|Main", false, true, false, 10_350L)
        assertEquals(PortaoColetaV3.Acao.COLETAR_DIRETO, dForte.acao)
    }

    @Test
    fun podaRetencaoELimiteDe128Janelas() {
        val c = DefaultControlEngine(maxTrackedWindows = 3, windowRetentionMs = 60_000L)
        c.recordCollected("pkg", "w1", 1_000L)
        c.recordCollected("pkg", "w2", 2_000L)
        c.recordCollected("pkg", "w3", 3_000L)
        c.recordCollected("pkg", "w4", 4_000L)
        assertEquals(3, c.trackedWindowCount())
        assertEquals("w4", c.lastWindowKey("pkg"))

        // Após 60s, antigas são removidas.
        c.recordCollected("pkg", "w5", 70_000L)
        assertEquals(1, c.trackedWindowCount())
    }
}
