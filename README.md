# cryo-tar

Tar archives from Cryo: read, write and safely unpack them, in Cryo alone.

- **Streams of any size.** A `Reader` walks an archive read from any
  `Read`, and a `Writer` writes one to any `Write`, from the standard
  library's I/O traits; an entry's data streams through either, so archives
  of any size pass through in constant memory.
- **The formats in use.** POSIX ustar with PAX extended headers (long and
  non-ASCII names, large sizes and ids, nanosecond times, any other
  record), GNU tar's long names and base-256 numbers, and the original Unix
  format. Archives written by GNU tar and bsdtar are part of the tests.
- **Safe to unpack.** `extract` checks every path and link before touching
  the disk: no entry is written outside the destination, through a
  symbolic link, or over an existing file unless asked, and limits on
  entries and sizes stop an oversized archive.
- **Reproducible archives.** `append_directory_all` packs a directory in a
  fixed order, and in reproducible mode records no times or owners, so the
  same files always make the same bytes.
- **One error type.** Every fallible call returns `Result<T, TarError>`,
  which says whether the archive was at fault, and where.
- **Nothing to link.** No C library and nothing to install.

```cryo
import Tar::{ ExtractOptions, TarError, Writer };
import std::fs::file::{ File };
import std::fs::path::{ Path };

function pack(directory: Path, archive: Path) -> Result<(), TarError> {
    mut file: File = File::create(archive)?;
    mut writer: Writer<File> = Writer::new(&file);
    writer.append_directory_all("package", directory)?;
    return writer.finish();
}

function unpack(archive: Path, destination: Path) -> Result<(), TarError> {
    mut file: File = File::open(archive)?;
    Tar::extract(&file, destination, &ExtractOptions::new())?;
    return Result::Ok(());
}
```

## Adding it to a program

Name it in the program's cryoconfig, by the git repository it is published
in or by a `path` on this machine, with the versions accepted:

```ini
[dependencies]
cryo-tar = { git = "https://github.com/jakelequire/cryo-tar", version = "0.1" }
```

and import it by its namespace, `Tar`:

```cryo
import Tar::{ ExtractOptions, Header, Reader, TarError, Writer };
```

The library needs Cryo 1.0.0 or later, on Windows or Linux (x86-64).

## A tour

### Reading

```cryo
mut file: File = File::open(path)?;
mut reader: Reader<File> = Reader::new(&file);
loop {
    match (reader.next_entry()?) {
        Option::Some(header) => {
            if (header.is_file() && header.path() == "package/manifest") {
                manifest = reader.read_data()?;
            }
        }
        Option::None => { break; }
    }
}
```

`next_entry` reads the next entry's header and returns it, or `None` at the
end of the archive; data not read is skipped. The entry's data comes from
`read_data` (all of it), `copy_data_to(sink)` (a buffer at a time), or the
reader itself, which is a `Read` limited to the entry. A `Header` holds the
path, the type (`EntryType`), the link target, permissions, owner, size,
modification time to the nanosecond, device numbers, and every PAX record
the reader did not apply itself (`extensions`, `extension(key)`).

Extended headers are applied for you: PAX records (an entry's own and the
archive's global ones), GNU long names and links, and ustar's name prefix.
Their total size is limited (`DEFAULT_METADATA_LIMIT`, 1 MiB, changed with
`set_metadata_limit`), so a damaged or hostile archive cannot make the
reader hold more. A name that is not valid UTF-8 is read as Latin-1, and
`has_utf8_names()` says so. GNU sparse files are read and marked
(`is_sparse()`), but not expanded.

### Writing

```cryo
mut writer: Writer<File> = Writer::new(&file);
writer.append(&Header::directory("docs"), Str::new("").as_bytes())?;
writer.append(&Header::file("docs/README.md", 0), readme.as_bytes())?;
writer.append_file("docs/logo.png", Path::from("assets/logo.png"))?;
writer.append_directory_all("src", Path::from("src"))?;
writer.finish()?;
```

`append` writes a header and its data, `append_from` a header and the data
a `Read` gives, and `begin_entry` opens an entry whose data is then written
through the writer's own `Write`. `append_file` adds a file, directory or
symbolic link from disk, and `append_directory_all` a whole tree, sorted,
with symbolic links stored as links and devices left out. Hard links on
disk are stored as separate files. `finish` writes the end of the archive;
dropping a writer finishes it quietly.

| Format | Long names | Large numbers | Non-ASCII names |
| --- | --- | --- | --- |
| `Format::Pax` (the default) | PAX records | PAX records | PAX records |
| `Format::Gnu` | GNU long-name entries | base-256 | stored as they are |
| `Format::Ustar` | split at a `/` up to 255 bytes, else refused | refused | stored as they are |

An entry is written in plain ustar whenever it fits, so a PAX archive of
short names reads anywhere. `set_reproducible(true)` makes `append_file` and
`append_directory_all` record times as the epoch, owners as 0 with no
names, and permissions as `0o755` for directories and executables, `0o777`
for symbolic links and `0o644` for the rest.

### Unpacking

```cryo
mut options: ExtractOptions = ExtractOptions::new();
options = options.symlinks(SymlinkPolicy::Refuse).hard_links(false).max_total_size(100 * 1024 * 1024);
const summary: ExtractSummary = Tar::extract(&file, destination, &options)?;
```

`extract` unpacks an archive read from any `Read` into a directory, made if
needed; `extract_from` unpacks from a `Reader` already open. An entry is
refused with `TarError::UnsafePath` when its path is absolute, names a
drive, climbs out with `..`, holds a backslash or a name Windows cannot
hold, or passes through a symbolic link; when it is a symbolic link whose
target leaves the destination; or when it is a hard link to anything but a
regular file already extracted. Symbolic links are made last, and
directories get their permissions and times after their contents.
Devices, pipes and sockets are skipped and counted.

| `ExtractOptions` setting | What it does |
| --- | --- |
| `symlinks(policy)` | `SymlinkPolicy::Inside` (the default) makes links that stay inside, `Skip` leaves them out, `Refuse` fails |
| `hard_links(allow)` | make hard links (on by default), or refuse them |
| `replace(allow)` | replace files and links already there (off by default; directories never are) |
| `permissions(apply)` | apply the archive's permission bits, without set-ID and sticky bits (on; Unix only) |
| `modified_times(apply)` | apply the archive's modification times (on) |
| `max_entries(limit)` | the most entries the archive may hold |
| `max_entry_size(limit)` | the largest file, in bytes |
| `max_total_size(limit)` | the most file data written, in bytes |

The `ExtractSummary` counts the files, directories, symbolic links and hard
links made, the entries skipped, and the bytes written. On Windows, making
symbolic links needs Developer Mode or the privilege to create them.

Extraction trusts the destination not to change under it while it runs:
another process making links in it at the same time could still redirect a
write.

### Compressed archives

The reader and writer take any `Read` and `Write`, so compression is a
stream around them. With
[cryo-zstd](https://github.com/jakelequire/cryo-zstd), a `.tar.zst`:

```cryo
mut file: File = File::create(path)?;
mut encoder: Encoder<File> = Encoder::new(&file, 19)?;
{
    mut writer: Writer<Encoder<File>> = Writer::new(&encoder);
    writer.set_reproducible(true);
    writer.append_directory_all("package", directory)?;
    writer.finish()?;
}
encoder.finish()?;

mut archive: File = File::open(path)?;
mut decoder: Decoder<File> = Decoder::new(&archive)?;
Tar::extract(&decoder, destination, &ExtractOptions::new())?;
```

### Errors

`TarError` says what went wrong: `Io` for the reader or writer under the
archive, `UnexpectedEnd`, `ChecksumMismatch`, `InvalidHeader` and
`InvalidExtendedHeader` for a damaged archive (with the byte offset where
there is one), `UnsafePath` for an entry extraction refused, `LimitExceeded`,
`Unrepresentable` for a header a format cannot hold, and others.
`is_corrupt_input()` says whether the archive is at fault rather than the
program, and `is_unsafe_path()` whether extraction refused a path. The
`Read` and `Write` traits carry only an `IoErrorKind`, so the reader and
writer keep the failure behind it: `last_error()`. Every variant prints a
message with `{error}`.

## Developing

```
cryo test                                # the library's tests
cd examples/tarball && cryo build
```

`examples/tarball` packs, lists and unpacks archives:
`build/tarball create <archive.tar> <directory>`, `list <archive.tar>` and
`extract <archive.tar> <directory>`. The tests include archives written by
GNU tar and bsdtar, in `tests/data/`; `tests/data/gnu-tar/make-archives.sh`
says how they were made.

## License

MIT; see `LICENSE`.
