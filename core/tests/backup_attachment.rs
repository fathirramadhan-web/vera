use vera_core::{backup, entry, Db};

fn tmp_dir(name: &str) -> std::path::PathBuf {
    let p = std::env::temp_dir().join(name);
    let _ = std::fs::remove_dir_all(&p);
    std::fs::create_dir_all(&p).unwrap();
    p
}

#[test]
fn backup_menyertakan_file_attachment() {
    let db: Db = vera_core::open_in_memory().unwrap();
    let src_dir = tmp_dir("vera-backup-attach-src");
    let dst_dir = tmp_dir("vera-backup-attach-dst");

    std::fs::create_dir_all(src_dir.join("attachments")).unwrap();
    let src = src_dir.join("attachments/bukti.jpg");
    std::fs::write(&src, b"FAKE-JPEG-BYTES").unwrap();
    let id = entry::attachment_add(
        &db, "expense", 1, "image/jpeg", src.to_str().unwrap(), 15,
    ).unwrap();

    // Export with attachment root so file bytes enter the ZIP.
    let bytes = backup::export_with_files(&db, Some(&src_dir)).unwrap();

    // Remove original file + row; import into a fresh DB with dst root.
    std::fs::remove_file(&src).unwrap();
    let db2: Db = vera_core::open_in_memory().unwrap();
    backup::import_with_files(&db2, &bytes, Some(&dst_dir)).unwrap();

    let rows = entry::attachment_list(&db2, "expense", 1).unwrap();
    let restored = rows.iter().find(|r| r["id"] == id).unwrap();
    let restored_path = restored["path"].as_str().unwrap();
    assert_eq!(std::fs::read(restored_path).unwrap(), b"FAKE-JPEG-BYTES");

    let _ = std::fs::remove_dir_all(&src_dir);
    let _ = std::fs::remove_dir_all(&dst_dir);
}
