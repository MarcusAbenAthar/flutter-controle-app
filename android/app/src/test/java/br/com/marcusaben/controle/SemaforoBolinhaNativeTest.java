package br.com.marcusaben.controle;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertNotSame;
import static org.junit.Assert.assertSame;

import android.app.Notification;
import android.app.NotificationManager;
import android.content.Context;
import android.content.SharedPreferences;

import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.Shadows;
import org.robolectric.shadows.ShadowSystemClock;

import java.lang.reflect.Field;
import java.time.Duration;
import java.util.List;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34)
public class SemaforoBolinhaNativeTest {
    private static final int ID_NOTIFICACAO = 8401;

    private Context app;
    private SharedPreferences prefs;
    private NotificationManager manager;

    @Before
    public void setUp() throws Exception {
        app = RuntimeEnvironment.getApplication();
        Shadows.shadowOf((android.app.Application) app)
                .grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS);
        prefs = app.getSharedPreferences("controle", Context.MODE_PRIVATE);
        prefs.edit().clear().commit();
        manager = (NotificationManager)
                app.getSystemService(Context.NOTIFICATION_SERVICE);
        resetarDedupe();
    }

    @Test
    public void semaforoPermaneceDesligadoPorPadrao() {
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        assertNull(notificacao());
    }

    @Test
    public void semBolinhaPublicaSomenteSinalComJanelaDeOitoSegundos() {
        configurarSemaforo();
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);

        Notification notification = notificacao();
        assertNotNull(notification);
        assertEquals(
                "🟢 Corrida boa",
                String.valueOf(notification.extras.getCharSequence(
                        Notification.EXTRA_TITLE)));
        assertNull(notification.extras.getCharSequence(
                Notification.EXTRA_TEXT));
        assertEquals(8_000L, notification.getTimeoutAfter());
    }

    @Test
    public void naoPublicaQuandoCustoOuDistanciaSaoInvalidos() {
        configurarSemaforo();
        prefs.edit().remove("config_motorista_v1").commit();
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        assertNull(notificacao());

        configurarSemaforo();
        SemaforoBolinha.aoVerCard(app, 30.0, 0.0);
        assertNull(notificacao());
    }

    @Test
    public void deduplicaMesmoSinalAteDoisSegundosEPermiteDepois() {
        configurarSemaforo();
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        Notification primeira = notificacao();
        assertNotNull(primeira);

        ShadowSystemClock.advanceBy(Duration.ofMillis(1_000));
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        assertSame(primeira, notificacao());

        ShadowSystemClock.advanceBy(Duration.ofMillis(1_000));
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        assertNotSame(primeira, notificacao());
    }

    @Test
    public void sinalDiferenteNaoEEngolidoPeloDedupeDoAnterior() {
        configurarSemaforo();
        SemaforoBolinha.aoVerCard(app, 30.0, 10.0);
        Notification primeira = notificacao();
        assertNotNull(primeira);

        ShadowSystemClock.advanceBy(Duration.ofMillis(500));
        SemaforoBolinha.aoVerCard(app, 20.0, 10.0);
        Notification segunda = notificacao();
        assertNotNull(segunda);
        assertNotSame(primeira, segunda);
        assertEquals(
                "🟡 Pensa bem",
                String.valueOf(segunda.extras.getCharSequence(
                        Notification.EXTRA_TITLE)));
    }

    private void configurarSemaforo() {
        prefs.edit()
                .putString("semaforo_corrida_v84", "1")
                .putString("bolinha_flutuante_v84", "0")
                .putString(
                        "config_motorista_v1",
                        "{\"custoCarroSemana\":100,"
                                + "\"kmSemana\":1000,"
                                + "\"consumoKmL\":10,"
                                + "\"precoCombustivel\":5}")
                .commit();
    }

    private Notification notificacao() {
        List<Notification> todas = Shadows.shadowOf(manager)
                .getAllNotifications();
        return todas.isEmpty() ? null : todas.get(0);
    }

    private void resetarDedupe() throws Exception {
        Field sinal = SemaforoBolinha.class.getDeclaredField("ultimoSinal");
        sinal.setAccessible(true);
        sinal.set(null, "");
        Field tempo = SemaforoBolinha.class.getDeclaredField("ultimoEmMs");
        tempo.setAccessible(true);
        tempo.setLong(null, 0L);
    }
}
