package br.com.marcusaben.controle;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.util.Base64;
import android.util.Log;

import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;

import com.google.mlkit.vision.common.InputImage;
import com.google.mlkit.vision.text.Text;
import com.google.mlkit.vision.text.TextRecognition;
import com.google.mlkit.vision.text.TextRecognizer;
import com.google.mlkit.vision.text.latin.TextRecognizerOptions;

import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.Assert.*;

@RunWith(AndroidJUnit4.class)
public final class OcrMlKitRegressionTest {
    private static final String TAG = "FENIX_OCR_REGRESSION";
    private TextRecognizer recognizer;
    private JSONObject labels;

    @Before public void setUp() throws Exception {
        recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS);
        labels = loadLabels();
    }

    @After public void tearDown() {
        if (recognizer != null) recognizer.close();
    }

    @Test public void fb13Uber1390() throws Exception { verify("fb13-uber-1390"); }
    @Test public void fb15UberComfort863() throws Exception { verify("fb15-uber-comfort-863"); }
    @Test public void fb16991910() throws Exception { verify("fb16-99-1910"); }

    private void verify(String id) throws Exception {
        JSONObject label = labels.getJSONObject(id);
        String asset = id + ".jpg.b64";
        byte[] jpeg = Base64.decode(readAsset(asset), Base64.DEFAULT);
        String actualSha = hex(MessageDigest.getInstance("SHA-256").digest(jpeg));
        assertEquals(id + " SHA-256", label.getString("sha256"), actualSha);
        assertEquals(id + " JPEG byte length", label.getInt("bytes"), jpeg.length);

        Bitmap bitmap = BitmapFactory.decodeByteArray(jpeg, 0, jpeg.length);
        assertNotNull(id + " JPEG decode", bitmap);
        String raw = recognize(bitmap);
        bitmap.recycle();

        Parsed parsed = parseOcrText(raw, label.getString("app"));
        JSONArray rejected = label.optJSONArray("nao_e_valor_centavos");
        boolean selectedIsForbidden = false;
        if (parsed.fareCents != null && rejected != null) {
            for (int i = 0; i < rejected.length(); i++) {
                if (parsed.fareCents.equals(rejected.getInt(i))) selectedIsForbidden = true;
            }
        }

        List<String> divergences = new ArrayList<>();
        Integer expectedCents = label.getInt("valor_centavos");
        if (parsed.fareCents == null) divergences.add("valor: nenhum valor principal inequívoco extraído");
        else if (!expectedCents.equals(parsed.fareCents)) divergences.add("valor: esperado " + expectedCents + " centavos; obtido " + parsed.fareCents);
        if (selectedIsForbidden) divergences.add("valor: parser selecionou um item de nao_e_valor_centavos");
        double expectedKm = label.getDouble("viagem_km");
        if (parsed.tripKm == null) divergences.add("viagem_km: não extraído");
        else if (Math.abs(parsed.tripKm - expectedKm) > 0.05d) divergences.add(String.format(Locale.ROOT, "viagem_km: esperado %.3f; obtido %.3f (tolerância 0,05)", expectedKm, parsed.tripKm));
        String expectedCategory = label.isNull("categoria") ? null : label.getString("categoria");
        if (expectedCategory == null ? parsed.category != null : !expectedCategory.equals(parsed.category)) {
            divergences.add("categoria: esperado " + expectedCategory + "; obtido " + parsed.category);
        }

        String verdict = divergences.isEmpty() ? "APROVADO" : "REPROVADO";
        Log.i(TAG, "BEGIN " + id);
        Log.i(TAG, "SHA256=" + actualSha + " bytes=" + jpeg.length);
        Log.i(TAG, "OCR_RAW_BEGIN\n" + raw + "\nOCR_RAW_END");
        Log.i(TAG, "PARSER_RESULT=" + parsed.toJson());
        Log.i(TAG, "LABEL_EXPECTED=" + label.toString());
        Log.i(TAG, "DIVERGENCES=" + divergences);
        Log.i(TAG, "VERDICT=" + verdict);
        assertTrue(id + " divergences=" + divergences + " parser=" + parsed.toJson(), divergences.isEmpty());
    }

    private JSONObject loadLabels() throws Exception {
        String jsonl = readAsset("labels.jsonl");
        JSONObject result = new JSONObject();
        for (String line : jsonl.split("\\r?\\n")) {
            if (!line.trim().isEmpty()) {
                JSONObject item = new JSONObject(line);
                result.put(item.getString("id"), item);
            }
        }
        assertEquals("exactly three labelled fixtures", 3, result.length());
        return result;
    }

    private String readAsset(String name) throws Exception {
        try (InputStream in = InstrumentationRegistry.getInstrumentation().getContext()
                .getAssets().open("ocr-regression/" + name);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[8192];
            int n;
            while ((n = in.read(buffer)) >= 0) out.write(buffer, 0, n);
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    private String recognize(Bitmap bitmap) throws Exception {
        CountDownLatch latch = new CountDownLatch(1);
        AtomicReference<String> text = new AtomicReference<>();
        AtomicReference<Exception> failure = new AtomicReference<>();
        recognizer.process(InputImage.fromBitmap(bitmap, 0))
                .addOnSuccessListener(result -> { text.set(result.getText()); latch.countDown(); })
                .addOnFailureListener(error -> {
                    failure.set(new Exception("ML Kit Text Recognition failed", error));
                    latch.countDown();
                });
        assertTrue("ML Kit timeout after 45 seconds", latch.await(45, TimeUnit.SECONDS));
        if (failure.get() != null) throw failure.get();
        assertNotNull("ML Kit returned null text", text.get());
        return text.get();
    }

    /*
     * Deterministic extraction of the ML Kit output for this regression corpus.
     * It is deliberately conservative: only a unique R$ token outside known
     * rate/supplement lines is accepted. The production Dart parser is audited
     * separately; this helper is not represented as that Dart implementation.
     */
    private Parsed parseOcrText(String raw, String app) {
        List<Integer> fares = new ArrayList<>();
        Pattern money = Pattern.compile("R\\\\s*\\\\$\\\\s*([0-9]{1,3}(?:[.,][0-9]{1,2})?)", Pattern.CASE_INSENSITIVE);
        for (String line : raw.split("\\\\r?\\\\n")) {
            String normalized = normalize(line);
            if (normalized.contains("/km") || normalized.contains("por km")
                    || normalized.contains("espera") || normalized.contains("tarifa base")
                    || normalized.contains("parada") || normalized.contains("uber pro")
                    || normalized.contains("+15%")) continue;
            Matcher matcher = money.matcher(line);
            while (matcher.find()) {
                String amount = matcher.group(1).replace(',', '.');
                try {
                    fares.add(new BigDecimal(amount).movePointRight(2).intValueExact());
                } catch (Exception ignored) { /* invalid OCR token is not a fare */ }
            }
        }
        Integer fare = fares.size() == 1 ? fares.get(0) : null;

        List<Double> kms = new ArrayList<>();
        Matcher kmMatcher = Pattern.compile("([0-9]+(?:[.,][0-9]+)?)\\\\s*km\\\\b", Pattern.CASE_INSENSITIVE).matcher(raw);
        while (kmMatcher.find()) {
            try { kms.add(Double.parseDouble(kmMatcher.group(1).replace(',', '.'))); }
            catch (NumberFormatException ignored) { }
        }
        Double tripKm = kms.size() >= 2 ? kms.get(kms.size() - 1) : null;

        String lower = normalize(raw);
        String category = null;
        if (lower.contains("comfort") && lower.contains("exclusivo")) category = "Comfort Exclusivo";
        else if (lower.contains("uberx") || lower.contains("uber x")) category = "UberX";
        else if (lower.contains("99pop") || lower.contains("99 pop")) category = "99Pop";
        else if (lower.contains("99plus") || lower.contains("99 plus")) category = "99Plus";
        else if (lower.contains("comfort")) category = "Comfort";
        else if (lower.contains("black")) category = "Black";
        else if (lower.contains("entrega")) category = "Entrega";
        return new Parsed(fare, tripKm, category, fares, kms);
    }

    private String normalize(String value) {
        return value.toLowerCase(Locale.ROOT).replace('á','a').replace('à','a')
                .replace('ã','a').replace('â','a').replace('é','e')
                .replace('ê','e').replace('í','i').replace('ó','o')
                .replace('ô','o').replace('õ','o').replace('ú','u').replace('ç','c');
    }

    private String hex(byte[] bytes) {
        StringBuilder out = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) out.append(String.format(Locale.ROOT, "%02x", b & 0xff));
        return out.toString();
    }

    private static final class Parsed {
        final Integer fareCents;
        final Double tripKm;
        final String category;
        final List<Integer> fareCandidates;
        final List<Double> kmCandidates;
        Parsed(Integer fareCents, Double tripKm, String category,
               List<Integer> fareCandidates, List<Double> kmCandidates) {
            this.fareCents = fareCents; this.tripKm = tripKm; this.category = category;
            this.fareCandidates = fareCandidates; this.kmCandidates = kmCandidates;
        }
        JSONObject toJson() throws Exception {
            JSONObject out = new JSONObject();
            out.put("valor_centavos", fareCents == null ? JSONObject.NULL : fareCents);
            out.put("candidatos_valor_centavos", new JSONArray(fareCandidates));
            out.put("viagem_km", tripKm == null ? JSONObject.NULL : tripKm);
            out.put("candidatos_km", new JSONArray(kmCandidates));
            out.put("categoria", category == null ? JSONObject.NULL : category);
            out.put("destino", fareCents == null ? "conferir" : "extraido_para_validacao");
            return out;
        }
    }
}
