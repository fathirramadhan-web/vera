/// Pesan peringatan backup — spec §6: ZIP tidak terenkripsi.
const backupUnencryptedWarning =
    'File cadangan ZIP ini TIDAK terenkripsi. Siapa pun yang memilikinya dapat '
    'membaca seluruh catatan dan lampiran. Simpan di tempat yang aman.';

String backupUnencryptedWarningFor(String locale) => locale == 'en'
    ? 'This ZIP backup file is NOT encrypted. Anyone with access to it can '
        'read all your records and attachments. Keep it in a safe place.'
    : backupUnencryptedWarning;

/// Ringkasan data yang ikut terhapus saat kendaraan dihapus (spec §6).
const vehicleDeleteCascade =
    'Menghapus kendaraan juga menghapus semua BBM, odometer, servis, '
    'pengeluaran, pajak, dokumen, pengingat, dan lampirannya.';

String vehicleDeleteCascadeFor(String locale) => locale == 'en'
    ? 'Deleting a vehicle also removes all associated fuel logs, odometer '
        'readings, maintenance records, expenses, taxes, documents, reminders, and attachments.'
    : vehicleDeleteCascade;
