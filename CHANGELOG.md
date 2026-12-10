# Changelog

## 0.1.0

The first release.

- `Reader`: walks the entries of an archive read from any `Read`, with each
  entry's data read whole (`read_data`), copied (`copy_data_to`), streamed
  (the reader is a `Read`) or skipped. Applies PAX extended headers (local
  and global), GNU long names and links, and the ustar name prefix, within
  a metadata limit (`DEFAULT_METADATA_LIMIT`, `set_metadata_limit`). Reads
  ustar, PAX, GNU and old GNU, and original Unix archives, octal and
  base-256 numbers, and either checksum; marks GNU sparse files.
- `Writer`: writes an archive to any `Write` in the PAX (default), GNU or
  ustar format (`Format`), as plain ustar whenever an entry fits. `append`,
  `append_from`, and `begin_entry` with data written through the writer;
  `append_file` and `append_directory_all` pack from disk, sorted, with an
  optional reproducible mode; `finish`, also on drop.
- `Header`, `EntryType` and `PaxRecord`: an entry's metadata, with
  constructors for files, directories and links, and every PAX record kept.
- `extract` and `extract_from`: unpack into a directory, refusing paths and
  links that would reach outside it or write through a link, with
  `ExtractOptions` for symbolic links (`SymlinkPolicy`), hard links,
  replacing, permissions, times and size limits, and an `ExtractSummary`.
- `TarError`, with `is_corrupt_input`, `is_unsafe_path` and the I/O error
  behind a failure.
- `examples/tarball`: a small program that creates, lists and unpacks
  archives.
