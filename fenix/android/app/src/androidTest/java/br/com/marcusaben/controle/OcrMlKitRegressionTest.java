package br.com.marcusaben.controle;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.util.Base64;
import android.util.Log;

import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;

import com.google.mlkit.vision.common.InputImage;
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
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.Assert.*;

@RunWith(AndroidJUnit4.class)
public final class OcrMlKitRegressionTest {
    private static final String TAG = "FENIX_OCR_REGRESSION";
    private static final String[] IDS = {
        "fb13-uber-1390", "fb15-uber-comfort-863", "fb16-99-1910"
    };
    private TextRecognizer recognizer;
    private JSONObject labels;
    private File resultFile;

    @Before public void setUp() throws Exception {
        recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS);
        labels = loadLabels();
        File outputDir = InstrumentationRegistry.getInstrumentation()
                .getTargetContext().getExternalFilesDir(null);
        assertNotNull("external app files directory unavailable", outputDir);
        resultFile = new File(outputDir, "ocr-mlkit-results.jsonl");
        if (resultFile.exists()) assertTrue(resultFile.delete());
        assertEquals("exactly three labelled fixtures", 3, labels.length());
    }

    @After public void tearDown() {
        if (recognizer != null) recognizer.close();
    }

    @Test public void runRealMlKitOnAllThreeSanitizedPhotos() throws Exception {
        for (String id : IDS) verifyAndExport(id);
        assertTrue("OCR JSONL result file missing", resultFile.isFile());
        assertTrue("OCR JSONL result file empty", resultFile.length() > 0);
        Log.i(TAG, "RESULT_FILE=" + resultFile.getAbsolutePath());
        Log.i(TAG, "RESULT_BYTES=" + resultFile.length());
    }

    private void verifyAndExport(String id) throws Exception {
        JSONObject label = labels.getJSONObject(id);
        byte[] jpeg = Base64.decode(readAsset(id + ".jpg.b64"), Base64.DEFAULT);
        String actualSha = hex(MessageDigest.getInstance("SHA-256").digest(jpeg));
        assertEquals(id + " SHA-256", label.getString("sha256"), actualSha);
        assertEquals(id + " JPEG byte length", label.getInt("bytes"), jpeg.length);

        Bitmap bitmap = BitmapFactory.decodeByteArray(jpeg, 0, jpeg.length);
        assertNotNull(id + " JPEG decode", bitmap);
        String raw = recognize(bitmap);
        bitmap.recycle();
        assertFalse(id + " ML Kit returned empty OCR", raw.trim().isEmpty());

        JSONObject result = new JSONObject();
        result.put("id", id);
        result.put("sha256", actualSha);
        result.put("bytes", jpeg.length);
        result.put("ocr_raw", raw);
        try (FileOutputStream out = new FileOutputStream(resultFile, true)) {
            out.write((result.toString() + "\n").getBytes(StandardCharsets.UTF_8));
            out.getFD().sync();
        }

        Log.i(TAG, "BEGIN " + id);
        Log.i(TAG, "SHA256=" + actualSha + " bytes=" + jpeg.length);
        Log.i(TAG, "OCR_RAW_BEGIN\n" + raw + "\nOCR_RAW_END");
        Log.i(TAG, "EXPORTED=" + resultFile.getAbsolutePath());
        Log.i(TAG, "END " + id);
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

    private String hex(byte[] bytes) {
        StringBuilder out = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) out.append(String.format(Locale.ROOT, "%02x", b & 0xff));
        return out.toString();
    }
}
