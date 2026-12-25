package org.mountaintraveler.link;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.AtomicFile;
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

/** One credential per installation. No component, network access or logs. */
public final class SecureLink {
    private static final String PROVIDER = "AndroidKeyStore";
    private static final String ALIAS = "mountain-traveler.gateway.v1";
    private static final String TRANSFORM = "AES/GCM/NoPadding";
    private static final int IV_BYTES = 12, TAG_BITS = 128;
    private static final String UNREADABLE = "!";

    private SecureLink() {}

    private static AtomicFile file(Context context) {
        return new AtomicFile(new File(context.getNoBackupFilesDir(), "gateway.v1"));
    }

    private static KeyStore keys() throws Exception {
        KeyStore store = KeyStore.getInstance(PROVIDER);
        store.load(null);
        return store;
    }

    private static SecretKey getKey(boolean create) throws Exception {
        KeyStore store = keys();
        if (store.containsAlias(ALIAS)) return (SecretKey) store.getKey(ALIAS, null);
        if (!create) return null;
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER);
        generator.init(new KeyGenParameterSpec.Builder(ALIAS,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build());
        return generator.generateKey();
    }

    private static byte[] contextId(Context context) {
        return (context.getPackageName()+"/"+ALIAS).getBytes(StandardCharsets.UTF_8);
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
        try {
            if (!valid(url, token)) return "invalid";
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            cipher.init(Cipher.ENCRYPT_MODE, getKey(true)); // Provider creates a fresh IV.
            byte[] iv = cipher.getIV();
            if (iv == null || iv.length != IV_BYTES) return "iv";
            cipher.updateAAD(contextId(context));
            String pair = url+"\n"+token;
            byte[] sealed = cipher.doFinal(pair.getBytes(StandardCharsets.UTF_8));
            AtomicFile out = file(context);
            FileOutputStream stream = out.startWrite();
            try {
                stream.write(iv);
                stream.write(sealed);
                out.finishWrite(stream);
            } catch (Exception e) {
                out.failWrite(stream);
                return "write";
            }
            return pair.equals(readLink(context)) ? "stored" : "verify";
        } catch (Exception e) {
            return "error";
        }
    }

    // Return empty only when absent; never return partial data on a failed open.
    public static synchronized String readLink(Context context) {
        try (FileInputStream in = file(context).openRead()) {
            byte[] data = new byte[3072];
            int size = 0;
            while (size < data.length) {
                int n = in.read(data, size, data.length - size);
                if (n < 0) break;
                size += n;
            }
            if (size >= data.length || size <= IV_BYTES + TAG_BITS/8) return UNREADABLE;
            SecretKey key = getKey(false);
            if (key == null) return UNREADABLE;
            Cipher cipher = Cipher.getInstance(TRANSFORM);
            cipher.init(Cipher.DECRYPT_MODE, key,
                        new GCMParameterSpec(TAG_BITS, Arrays.copyOf(data, IV_BYTES)));
            cipher.updateAAD(contextId(context));
            String pair = new String(cipher.doFinal(data, IV_BYTES, size - IV_BYTES), StandardCharsets.UTF_8);
            int split = pair.indexOf('\n');
            if (split <= 0 || !valid(pair.substring(0, split), pair.substring(split + 1))) return UNREADABLE;
            return pair;
        } catch (FileNotFoundException e) {
            return "";
        } catch (Exception e) {
            return UNREADABLE;
        }
    }

    public static synchronized String forgetLink(Context context) {
        try {
            AtomicFile link = file(context);
            link.delete();
            KeyStore store = keys();
            if (store.containsAlias(ALIAS)) store.deleteEntry(ALIAS);
            return !store.containsAlias(ALIAS) && !link.getBaseFile().exists() ? "forgotten" : "verify";
        } catch (Exception e) {
            return "error";
        }
    }
}
