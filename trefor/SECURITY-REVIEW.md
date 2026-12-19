# Trefor security review

## Scope and impact

This review covers fixed-size buffers and table/stack indexing in the Trefor
preprocessor C sources and headers. The confirmed issues are reachable through
crafted `.trf` inputs and produce out-of-bounds reads/writes or invalid memory
operations. Affected programs can crash or corrupt memory while processing
untrusted input. No code-execution impact has been demonstrated.

The full buffer inventory, boundary-test matrix, and representative sanitizer
traces are in [tests/BUFFER_AUDIT.md](tests/BUFFER_AUDIT.md). The findings below
are grouped by distinct failing code paths; tests intentionally retain
reproducers until fixes are made.

## Confirmed findings

| # | Severity | Location | Finding | Evidence |
|---|---|---|---|---|
| 1 | HIGH | `pass1.c:513` | An overlong card makes `LC-lcard-1` negative; it is passed to `memset` as a large unsigned size. | ASan `negative-size-param`; `21_card_header_256`, `_257`, `_511`. |
| 2 | HIGH | `pass1.c:1213, 1226, 1235`; `trefor.c:152` | An overlong include filename can overrun `FileName`; a related path-building/open operation reads past its global buffer. | ASan/UBSan; `23_include_name_254` through `_256`. |
| 3 | HIGH | `pass1.c:580` | Alias count can exceed the allocated alias table and write past its heap allocation. | ASan heap-buffer-overflow; `25_alias_count_2048`. |
| 4 | HIGH | `pass1.c:1248` | Include nesting can push the one-based cursor beyond the five-entry include-level arrays. | ASan/UBSan; `27_include_depth_5` and `_6`. |
| 5 | HIGH | `pass1.c:1141` | Node-table indexing reaches index 2048 in a 2048-entry table. | ASan/UBSan; `28_node_count_2047` and `_2048`. |
| 6 | HIGH | `pass2.c:440` | A 256-character alias overruns the fixed-size alias buffer. | ASan/UBSan; `24_alias_name_256`. |
| 7 | HIGH | `pass2.c:666` | A DO-variable name at the fixed limit writes beyond the `VARDO` array. | ASan/UBSan; `30_do_variable_64` and `_65`. |
| 8 | HIGH | `pass2.c:671` | DO nesting indexes beyond the 64-entry state stack. | ASan/UBSan; `31_do_depth_63` through `_65`. |
| 9 | HIGH | `pass2.c:643` | IF nesting indexes beyond the 256-entry state stack. | ASan/UBSan; `32_if_depth_255` through `_257`. |
| 10 | HIGH | `pass1.c:745`; `pass2.c:774` | Case nesting exceeds the case/state stack bounds. | ASan/UBSan; `33_case_depth_199` through `_201`. |
| 11 | HIGH | `pass2.c:514` | Alias expansion depth exceeds the 200-entry alias stack. | ASan/UBSan; `34_alias_depth_201`. |
| 12 | HIGH | `pass1.c:641` | Procedure count can index beyond the 32-entry procedure table. | ASan/UBSan; `37_procedure_count_32` and `_33`. |
| 13 | HIGH | `pass1.c:1054` | Call count can write beyond the allocated call table. | ASan heap-buffer-overflow; `38_call_count_256`. |

## Additional unconfirmed boundary risks

These sites lack strict bounds checks in the reviewed paths, but the current
`.trf` templates did not isolate a sanitizer failure. They are static-review
risks, not confirmed runtime findings:

| Severity | Location | Risk / limitation |
|---|---|---|
| MEDIUM | `pass1.c:154-156, 664-680`; `Cind`/`Root` | One-based cursors may reach index 256 in 256-entry arrays. Long input hits the card-padding failure first, so these writes were not isolated. |
| MEDIUM | `pass1.c:1138-1152, 1257`; `Lind` | The global local-index cursor is incremented and used without a strict upper-bound guard. `29_local_index_pool_*` did not reproduce an overflow. |
| MEDIUM | `pass1.c:353-372, 664-680`; `tun.c:247-274` | Profile synonym counts are not capped before table writes; dedicated profile/configuration fixtures are needed to verify reachability and exact threshold. |
| MEDIUM | `trfu.c:91-99, 359-375` | A 32-character rule can be followed by a terminator at `Rule[32]`, outside the 32-byte field. No executable-level fixture was run. |
| MEDIUM | `trfu.c:74, 97-98, 435-444, 713-724` | Configuration and command-line data are copied/concatenated into 128-byte fields without a demonstrated fit check. No executable-level fixture was run. |
| MEDIUM | `trefor.c:235-258, 317-348` and corresponding `trefor_95.c` code | Path and filename copies use fixed-size arrays without complete length validation; an empty output-directory argument can also read before the buffer. Not reproduced by the `.trf` corpus. |

The `LDEFMAX` definition-text and tested aggregate `LINDMAX` boundaries did not
produce sanitizer findings. The main text buffer's checked limit reports
`Internal buffer is full` and exits with status 32; it is not included as a
confirmed overflow.

## Validation

The sanitizer build ran 72 corpus cases and the golden suite (73 CTest tests):
30 corpus cases failed with the reproduced ASan/UBSan findings, while 42
corpus cases and the golden suite passed. These failures are retained as
regressions. On the macOS/AppleClang run, LeakSanitizer was unavailable; ASan
and UBSan were enabled. No preprocessor `.c` or `.h` source was changed as
part of this test-and-audit work.
