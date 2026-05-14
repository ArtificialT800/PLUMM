enum TransferStatus {done, error, skipped}

class UploadEntry {
    final String filename;
    final TransferStatus status;
    final String? message;
    const UploadEntry(this.filename, this.status, [this.message]);
}