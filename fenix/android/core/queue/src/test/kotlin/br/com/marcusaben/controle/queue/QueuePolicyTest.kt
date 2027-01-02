package br.com.marcusaben.controle.queue

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 6 (:core:queue).
 */
class QueuePolicyTest {

    @Test
    fun prioridadeRespeitaFasesComOlho() {
        val q = DefaultQueuePolicy()
        assertEquals(2, q.eventPriority("com.ubercab.driver", listOf("Corrida aceita", "A caminho do passageiro")))
        assertEquals(2, q.eventPriority("com.app99.driver", listOf("Corrida cancelada")))
        assertEquals(1, q.eventPriority("com.ubercab.driver", listOf("A caminho do destino")))
        assertEquals(0, q.eventPriority("com.ubercab.driver", listOf("Menu inicial")))
    }

    @Test
    fun avisoFormataValorKmOuConferirHonesto() {
        val q = DefaultQueuePolicy()
        val completo = q.noticeText("Uber", "Comfort", 20.0, 10.0)
        assertTrue(completo.contains("Uber Comfort"))
        assertTrue(completo.contains("R$ 20,00"))
        assertTrue(completo.contains("10,0 km"))
        assertTrue(completo.contains("R$ 2,00/km"))
        assertTrue(completo.contains("em andamento"))

        val semValor = q.noticeText("99", "", 0.0, 5.0)
        assertTrue(semValor.contains("valor do card não capturado — conferir"))
        assertTrue(semValor.contains("5,0 km"))
        assertFalse(semValor.contains("/km"))
    }

    @Test
    fun throttleEEviccaoPreservamEventosFortes() {
        val q = DefaultQueuePolicy()
        assertFalse(q.shouldThrottleEvent("uber|oferta", 10_000L, 8_000L))
        assertTrue(q.shouldThrottleEvent("uber|oferta", 15_000L, 8_000L))
        assertFalse(q.shouldThrottleEvent("uber|oferta", 18_000L, 8_000L))

        assertEquals(1, q.evictionIndex(listOf(2, 0, 2), 2))
        assertEquals(0, q.evictionIndex(listOf(1, 2, 2), 2))
        assertEquals(-1, q.evictionIndex(listOf(2, 2), 0))
    }
}
