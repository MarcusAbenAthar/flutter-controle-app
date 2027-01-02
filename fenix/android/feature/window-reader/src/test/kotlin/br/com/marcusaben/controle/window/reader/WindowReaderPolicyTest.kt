package br.com.marcusaben.controle.window.reader

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Testes unitários JVM Kotlin do Corte 8 (:feature:window-reader).
 */
class WindowReaderPolicyTest {

    @Test
    fun nomeiaEventosAcessibilidadeEDesconhecidos() {
        val p = DefaultWindowReaderPolicy()
        assertEquals("window-state", p.eventName(DefaultWindowReaderPolicy.TYPE_WINDOW_STATE_CHANGED))
        assertEquals("window-content", p.eventName(DefaultWindowReaderPolicy.TYPE_WINDOW_CONTENT_CHANGED))
        assertEquals("windows-changed", p.eventName(DefaultWindowReaderPolicy.TYPE_WINDOWS_CHANGED))
        assertEquals("evento-99", p.eventName(99))
    }

    @Test
    fun fracaoTopoPorTipoDeCardEApp() {
        val p = DefaultWindowReaderPolicy()
        assertEquals(0.30, p.searchTopFraction("com.ubercab.driver", listOf("Radar de viagens")), 0.001)
        assertEquals(0.35, p.searchTopFraction("com.ubercab.driver", listOf("Uber Reserve agendada")), 0.001)
        assertEquals(0.38, p.searchTopFraction("com.ubercab.driver", listOf("Exclusivo", "R$ 18,50")), 0.001)
        assertEquals(0.10, p.searchTopFraction("com.app99.driver", listOf("Opcoes de corridas", "Escolher")), 0.001)
        assertEquals(0.32, p.searchTopFraction("com.app99.driver", listOf("99Pop", "R$ 19,10")), 0.001)
    }

    @Test
    fun identificaPacoteAlvoESinalForte() {
        val p = DefaultWindowReaderPolicy()
        val alvos = setOf("com.ubercab.driver", "com.app99.driver")
        assertTrue(p.isTargetPackage("com.ubercab.driver", alvos))
        assertFalse(p.isTargetPackage("com.whatsapp", alvos))
        assertFalse(p.isTargetPackage(null, alvos))
        assertTrue(p.isStrongWindowText(listOf("R$ 18,50", "5 min (2,5 km)", "Aceitar")))
        assertFalse(p.isStrongWindowText(listOf("Menu inicial")))
    }
}
