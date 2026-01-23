/// Pesan peringatan backup — spec §6: ZIP tidak terenkripsi.
const backupUnencryptedWarning =
    'File cadangan ZIP ini TIDAK terenkripsi. Siapa pun yang memilikinya dapat '
    'membaca seluruh catatan dan lampiran. Simpan di tempat yang aman.';

/// Ringkasan data yang ikut terhapus saat kendaraan dihapus (spec §6).
const vehicleDeleteCascade =
    'Menghapus kendaraan juga menghapus semua BBM, odometer, servis, '
    'pengeluaran, pajak, dokumen, pengingat, dan lampirannya.';
