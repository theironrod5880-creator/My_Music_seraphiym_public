package app.seraphiym.studio;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import java.io.File;
import java.io.FileNotFoundException;

/**
 * FileProvider-equivalent built on the framework ContentProvider (the
 * manual offline build has no AndroidX to download). Serves ONLY files
 * under filesDir/inbox_received, filesDir/share_out and
 * cacheDir/share_out, read-only, and only to apps holding a per-intent
 * URI grant (exported=false, grantUriPermissions=true in the manifest).
 * URI form: content://<package>.fileprovider/<inbox|share|cache_share>/<name>
 */
public class ShareFileProvider extends ContentProvider {
    private File resolve(Uri uri) throws FileNotFoundException {
        if (getContext() == null) throw new FileNotFoundException("no context");
        java.util.List<String> seg = uri.getPathSegments();
        if (seg.size() != 2) throw new FileNotFoundException("bad path");
        File base;
        if ("inbox".equals(seg.get(0))) base = new File(getContext().getFilesDir(), "inbox_received");
        else if ("share".equals(seg.get(0))) base = new File(getContext().getFilesDir(), "share_out");
        else if ("cache_share".equals(seg.get(0))) base = new File(getContext().getCacheDir(), "share_out");
        else throw new FileNotFoundException("bad root");
        try {
            File f = new File(base, seg.get(1));
            String canonBase = base.getCanonicalPath();
            String canon = f.getCanonicalPath();
            if (!canon.startsWith(canonBase + File.separator)) throw new FileNotFoundException("outside root");
            if (!f.isFile()) throw new FileNotFoundException("not a file");
            return f;
        } catch (java.io.IOException e) {
            throw new FileNotFoundException(e.getMessage());
        }
    }

    public static String mimeForName(String name) {
        String n = name == null ? "" : name.toLowerCase(java.util.Locale.US);
        if (n.endsWith(".apk")) return "application/vnd.android.package-archive";
        if (n.endsWith(".json")) return "application/json";
        if (n.endsWith(".mp3")) return "audio/mpeg";
        if (n.endsWith(".wav")) return "audio/wav";
        if (n.endsWith(".m4a")) return "audio/mp4";
        if (n.endsWith(".mp4")) return "video/mp4";
        if (n.endsWith(".webm")) return "video/webm";
        if (n.endsWith(".png")) return "image/png";
        if (n.endsWith(".jpg") || n.endsWith(".jpeg")) return "image/jpeg";
        if (n.endsWith(".txt") || n.endsWith(".md")) return "text/plain";
        return "application/octet-stream";
    }

    @Override public boolean onCreate() { return true; }

    @Override public ParcelFileDescriptor openFile(Uri uri, String mode) throws FileNotFoundException {
        if (!"r".equals(mode)) throw new FileNotFoundException("read only");
        return ParcelFileDescriptor.open(resolve(uri), ParcelFileDescriptor.MODE_READ_ONLY);
    }

    @Override public String getType(Uri uri) {
        try { return mimeForName(resolve(uri).getName()); }
        catch (Exception e) { return "application/octet-stream"; }
    }

    @Override public Cursor query(Uri uri, String[] projection, String sel, String[] args, String sort) {
        MatrixCursor c = new MatrixCursor(new String[]{OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE});
        try {
            File f = resolve(uri);
            c.addRow(new Object[]{f.getName(), f.length()});
        } catch (Exception ignored) {}
        return c;
    }

    @Override public Uri insert(Uri uri, ContentValues values) { throw new UnsupportedOperationException("read only"); }
    @Override public int delete(Uri uri, String sel, String[] args) { return 0; }
    @Override public int update(Uri uri, ContentValues v, String sel, String[] args) { return 0; }
}
