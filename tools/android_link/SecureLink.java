package org.mountaintraveler.link;

import android.app.Activity;
import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.AtomicFile;
import android.view.Window;
import android.view.WindowManager;
import java.lang.ref.WeakReference;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONObject;

/** Private, individually authenticated records. No component, networking or logs. */
public final class SecureLink {
    private static final String PROVIDER = "AndroidKeyStore";
    private static final String GATEWAY = "gateway.v1";
    private static final String DIRECT = "direct.v1";
    private static final String USAGE = "usage.v1";
    private static final int MAX_BYTES = 65536;
    private static final String TRANSFORM = "AES/GCM/NoPadding";
    private static final int IV_BYTES = 12, TAG_BITS = 128;
    private static final String UNREADABLE = "!";

    private SecureLink() {}

    private static AtomicFile file(Context context, String record) {
        File directory = context.getNoBackupFilesDir();
        if (directory == null || !directory.isDirectory()) throw new IllegalStateException();
        return new AtomicFile(new File(directory, record));
    }

    private static String alias(String record) {
        return "mountain-traveler." + record;
    }

    private static KeyStore keys() throws Exception {
        KeyStore store = KeyStore.getInstance(PROVIDER);
        store.load(null);
        return store;
    }

    private static SecretKey getKey(String record, boolean create) throws Exception {
        KeyStore store = keys();
        String name = alias(record);
        if (store.containsAlias(name)) return (SecretKey) store.getKey(name, null);
        if (!create) return null;
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER);
        generator.init(new KeyGenParameterSpec.Builder(name,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build());
        return generator.generateKey();
    }

    private static byte[] contextId(Context context, String record) {
        return (context.getPackageName()+"/"+alias(record)).getBytes(StandardCharsets.UTF_8);
    }

    private static boolean valid(String url, String token) {
        if (url == null || token == null || url.length() > 512) return false;
        // The built-in offline demo has no secret. Other plaintext URLs are session-only.
        if ("http://127.0.0.1:8787".equals(url) && "mountain-local".equals(token)) return true;
        if (!url.matches("https://[a-zA-Z0-9.-]+(:[0-9]{1,5})?(/[a-zA-Z0-9_.~-]+)*")) return false;
        URI endpoint = URI.create(url);
        // Optional private-server public anchor travels inside the same
        // authenticated record. Never store a USB bearer or provider key.
        int split = token.indexOf(' ');
        if (split >= 0) {
            if (endpoint.getPort() != 18157 || !token.substring(split+1).matches("[A-Za-z0-9_-]{256,1600}")) return false;
            token = token.substring(0, split);
        }
        return endpoint.getHost() != null && endpoint.getPort() != 0 && endpoint.getPort() <= 65535
                && token.matches("[!-~]{24,256}") && !token.regionMatches(true, 0, "sk-", 0, 3);
    }

    public static synchronized String writeLink(Context context, String url, String token) {
        if (url == null || token == null || url.indexOf('\n') >= 0) return "invalid";
        return write(context, GATEWAY, url+"\n"+token);
    }

    public static synchronized String readLink(Context context) {
        return read(context, GATEWAY);
    }

    public static synchronized String forgetLink(Context context) {
        return forget(context, GATEWAY);
    }

    public static synchronized String writeDirect(Context context, String value) {
        return write(context, DIRECT, value);
    }

    public static synchronized String readDirect(Context context) {
        return read(context, DIRECT);
    }

    public static synchronized String forgetDirect(Context context) {
        return forget(context, DIRECT);
    }

    // No erase operation for the installation ledger. Never replace damaged usage
    // with fresh counters, even if a caller missed the error from readUsage.
    public static synchronized String writeUsage(Context context, String value) {
        if (UNREADABLE.equals(read(context, USAGE))) return "error";
        return write(context, USAGE, value);
    }

    public static synchronized String readUsage(Context context) {
        return read(context, USAGE);
    }

    private static boolean validRecord(String record, String value) throws Exception {
        if (value == null || value.isEmpty() || value.length() > MAX_BYTES) return false;
        if (GATEWAY.equals(record)) {
            int split = value.indexOf('\n');
            return split > 0 && valid(value.substring(0, split), value.substring(split + 1));
        }
        JSONObject data = new JSONObject(value);
        if (data.length() == 0 || data.has("error")) return false;
        if (USAGE.equals(record)) return !data.has("key") && !data.has("api_key");
        if (!DIRECT.equals(record) || !(data.get("active") instanceof Boolean)) return false;
        for (String field : new String[]{"calls", "budget", "input_rate", "output_rate"}) {
            if (!(data.get(field) instanceof Number)) return false;
            double number = data.getDouble(field);
            if (!(number >= 0 && number <= 9007199254740991L && number == Math.floor(number))) return false;
        }
        if (!(data.get("key") instanceof String) || !(data.get("base") instanceof String)
                || !(data.get("model") instanceof String)) return false;
        URI endpoint = URI.create(data.getString("base"));
        return "https".equals(endpoint.getScheme()) && endpoint.getHost() != null
                && endpoint.getUserInfo() == null && endpoint.getQuery() == null && endpoint.getFragment() == null
                && endpoint.getPort() != 0 && endpoint.getPort() <= 65535
                && data.getString("key").matches("[!-~]{1,1024}")
                && !data.getString("model").trim().isEmpty();
    }

    private static String write(Context context, String record, String value) {
        try {
            if (!validRecord(record, value)) return "invalid";
            byte[] plain = value.getBytes(StandardCharsets.UTF_8);
            if (plain.length > MAX_BYTES) return "invalid";
            AtomicFile out = file(context, record);
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            cipher.init(Cipher.ENCRYPT_MODE, getKey(record, true)); // Provider creates a fresh IV.
            byte[] iv = cipher.getIV();
            if (iv == null || iv.length != IV_BYTES) return "iv";
            cipher.updateAAD(contextId(context, record));
            byte[] sealed = cipher.doFinal(plain);
            FileOutputStream stream = out.startWrite();
            try {
                stream.write(iv);
                stream.write(sealed);
                stream.getFD().sync();
                out.finishWrite(stream);
            } catch (Exception e) {
                out.failWrite(stream);
                return "write";
            }
            return value.equals(read(context, record)) ? "stored" : "verify";
        } catch (Exception e) {
            return "error";
        }
    }

    private static boolean absent(File base) {
        return !base.exists() && !new File(base+".bak").exists() && !new File(base+".new").exists();
    }

    // A missing file alongside an existing alias is not a first installation.
    private static String read(Context context, String record) {
        try (FileInputStream in = file(context, record).openRead()) {
            byte[] data = new byte[MAX_BYTES + IV_BYTES + TAG_BITS/8 + 1];
            int size = 0;
            while (size < data.length) {
                int n = in.read(data, size, data.length - size);
                if (n < 0) break;
                size += n;
            }
            if (size >= data.length || size <= IV_BYTES + TAG_BITS/8) return UNREADABLE;
            SecretKey key = getKey(record, false);
            if (key == null) return UNREADABLE;
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            cipher.init(Cipher.DECRYPT_MODE, key,
                        new GCMParameterSpec(TAG_BITS, Arrays.copyOf(data, IV_BYTES)));
            cipher.updateAAD(contextId(context, record));
            String value = new String(cipher.doFinal(data, IV_BYTES, size - IV_BYTES), StandardCharsets.UTF_8);
            return validRecord(record, value) ? value : UNREADABLE;
        } catch (FileNotFoundException e) {
            try {
                return absent(file(context, record).getBaseFile()) && !keys().containsAlias(alias(record))
                        ? "" : UNREADABLE;
            } catch (Exception unavailable) {
                return UNREADABLE;
            }
        } catch (Exception e) {
            return UNREADABLE;
        }
    }

    private static String forget(Context context, String record) {
        try {
            AtomicFile link = file(context, record);
            link.delete();
            KeyStore store = keys();
            String name = alias(record);
            if (store.containsAlias(name)) store.deleteEntry(name);
            return !store.containsAlias(name) && absent(link.getBaseFile()) ? "forgotten" : "verify";
        } catch (Exception e) {
            return "error";
        }
    }

    // Accessed only on the UI thread. Clear only a flag added by this bridge.
    private static WeakReference<Window> protectedWindow = new WeakReference<>(null);

    public static String protectInput(Activity activity, boolean enable) {
        if (activity == null || activity.isFinishing() || activity.isDestroyed()) return "error";
        activity.runOnUiThread(() -> {
            Window window = activity.getWindow();
            if (window == null) return;
            int secure = WindowManager.LayoutParams.FLAG_SECURE;
            if (enable && (window.getAttributes().flags & secure) == 0) {
                window.addFlags(secure);
                protectedWindow = new WeakReference<>(window);
            } else if (!enable && protectedWindow.get() == window) {
                window.clearFlags(secure);
                protectedWindow.clear();
            }
        });
        return "queued";
    }
}
