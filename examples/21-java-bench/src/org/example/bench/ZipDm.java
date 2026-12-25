// ZipDm.java - put a profile in a .dm file. Usage: ZipDm primary.prof base.dm
package org.example.bench;

import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public class ZipDm {
    /** Writes one entry; its name is fixed: ART looks for "primary.prof" in the archive. */
    public static void main(String[] args) throws IOException {
        try (ZipOutputStream zip = new ZipOutputStream(new FileOutputStream(args[1]))) {
            zip.putNextEntry(new ZipEntry("primary.prof"));
            zip.write(Files.readAllBytes(Path.of(args[0])));
            zip.closeEntry();
        }
    }
}
