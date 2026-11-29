# Technical overview: compilation and VM execution

The compiler generates real 32-bit x86 machine code and writes it, together with the global data, into one memory array `mem[]`. `run()` in `mc-vm.c` then interprets that code. The VM decodes the same x86 subset the compiler emits, using the real Intel encodings. The same bytes can also be written unchanged to a Linux executable with `-o`. The pipeline is:

```mermaid
flowchart LR
    A[source file + includes] --> B[Lexer: nextSym]
    B --> C[Parser: defs / statement / expr]
    C --> D[AST pool: nodes]
    C --> E[Symbol tables: functions, variables]
    C --> M[mem: globals written during parsing]
    D --> F[Program checks: main, undefined functions, checkArrayRefs]
    F --> G[Codegen: c]
    E --> G
    G --> M
    M --> J[VM: run, with -r]
    M --> X[ELF executable, with -o]
    G --> L[Listing, with -l]
```

## Source layout

- `mc.c`: the compiler, in one file. It holds the lexer (tokenization, the source/include stack, and error reporting), the parser (AST nodes, function and variable tables, global variable storage, and program checks), x86 code generation, call patching, the ELF executable writer (`saveExecutable()`), and `main()`.
- `mc.h`: shared types, structures, sizes, and defines
- `mc-vm.c`: the x86 decoder and `run()` interpreter, with `mem[]`, `loadInt()` and `storeInt()`. It also holds the disassembler (`disassemble()`) and the code listing (`listing()`).
- The code listing: option `-l` writes a disassembly of the generated code to `listing.txt` (`listing()` in [mc-vm.c](/home/chris/code/mc/mc-vm.c)). `make test-listing` checks that listing against `listing-expected.txt`.
- `lib/*.mc`: min-c source libraries included by programs, not C headers. `strcatc` does not check capacity, so the array must have room for the new character and the terminating zero. 

## 1. Lexer

- `nextCh()` reads from `inputFp` and counts newlines in `lineNumber`.
- `nextSym()` produces token codes such as `ID`, `INT`, `STRING_LITERAL`, `PLUS_PLUS`, and `RETURN_SYM`. `++` and `--` are single tokens, so `a--b` is a syntax error; write `a - -b`.
- Keywords are matched against `reservedWords[]`, and each keyword's token value is its index there, so `reservedWords[]` and the `*_SYM` enum in `mc.h` must stay in the same order. Reserved words are `do`, `else`, `if`, `while`, `void`, `int`, `char`, `return`, `const`, `register`, and `for`. Using `void` or `for` is a compile error, since neither is supported. `syscall` is a built-in name, so a function cannot use it. Only `//` line comments are skipped. Character and string literals support a fixed escape set; any other escaped character stands for itself.
- `#include "path"` is a directive handled in `nextSym()`, which calls `includeFile()` instead of returning a token. `includeFile()` splices the named file's text in place. Paths are opened as written, so they resolve relative to the working directory, not the including file. Each path string is read once. `closeSource()` returns to the includer at EOF.
- `qFail(cond, msg)` prints `path:line:` before every compile error.
- The input file is a required command-line argument; see the command line section of `README.md`.

## 2. Parser: builds an AST, not code

- `defs()` handles top-level globals, constants, and functions. `variableDeclarations()` handles global `int` and `char` scalars and arrays, including string initializers. A global scalar initializer is parsed as an expression, converted for `char` globals, and must fold to a constant at parse time; a non-constant initializer is a compile error.
- `const int NAME = <expr>;` and `const char NAME = <expr>;` declare a global scalar constant. The initializer must fold to a constant (other constants may be used). `char` constants are converted like `char` globals, so `const char kB = 300;` is 44. The parser stores the value in a table and `nameNode()` substitutes a `CST` node, so the code generator and the executable need no change and the constant takes no storage. Assignment, `++`/`--`, and indexing of a constant are compile errors, and a local or parameter with the same name shadows it. Constants are global only and must be declared before the code that uses them.
- `parseFunctionDefinition()` records each function in `functions[]`, including its return type, parameter types and array flags, locals, and body. A prototype (a header ending in `;`) records the same signature without a body. A function's index is assigned on first reference, but a call must follow a prototype or definition of that function.
- Statements and expressions become `node` structs in the fixed pool `nodes[MAX_NODES]`. Each node has a `kind`, up to three children (`o1`, `o2`, `o3`), and a `val`.
- A `register int` local is parsed in `statement()` and gets a `localReg[]` entry (`ebx`, `esi`, or `edi`) in `struct function_s`. Its frame slot is still allocated, so local indexes don't change. Only non-pointer, non-array `int` locals qualify, and there are at most `MAX_PINNED` (3) per function.
- Locals are resolved to frame slots at parse time. Each declaration keeps its own slot. `localIndex()` searches only the locals still in scope, innermost first, and `block()` clears the `localInScope` flags of a block's locals at its `}`. A duplicate is an error only in the same block, or against a parameter in the function body. Parameters use negative `val` (`-index-1`) to distinguish them from globals. Int and char globals both live in `mem[]`, addressed by byte offset. Int scalars and int array elements take 4 bytes, read and written by `loadInt`/`storeInt`; char globals and char array elements take one byte each. The parser records each scalar or array element's `int`/`char` type for conversions and array argument checks.
- Local slots follow the parameters in a function frame. Their encoded local index includes the function's parameter count; parameter indexes are relative to the start of the frame.
- Each `statement()` call builds one node tree, for example `IF1`, `WHILE`, `DO`, `SEQ`, `EXPR`, `RETURN_NODE`.
- A local declaration with an initializer becomes a `SET` to the local, wrapped in `EXPR` and sequenced with `SEQ`. `char` locals convert the value first. The initializer runs each time the declaration executes, so it works inside loops.
- Arithmetic and bitwise operators (`+ - * / % & | ^ << >>`) have no precedence. `>>` is an arithmetic shift, so `-8 >> 1` is `-4`, and the shift count is masked to 5 bits like x86. `sum()` applies them strictly left to right, so `2 + 3 * 4` is `20` and `6 | 1 & 2` is `2`. Use parentheses to change the order. `~` is a unary operator on a term, like unary `-`. Assignment is a statement, not an expression: `statement()` parses an expression, and if it is followed by `=`, `assignment()` requires a `VAR`, `LOCAL`, or `ARRAY_GET` target. `a = b = 1;`, `if (a = 1)`, and `emit(a = 1)` are syntax errors.
- Unary minus is lowered to `0 - term`. Integer literals are never negative.
- `x++`, `x--`, `++x`, and `--x` apply to scalar locals, parameters, and globals. The parser builds `POST_INC` or `PRE_INC` nodes; postfix yields the old value and prefix the new. Applying them to arrays or literals is an error.
- Comparison operators (`<`, `>`, `<=`, `>=`, `==`, `!=`) produce `1` when true and `0` when false.
- `&&` and `||` are short-circuit and produce `1` or `0`. The right operand is skipped when the left one decides the result. They sit below comparisons, so `1 < 2 && 3 > 2` works without parentheses.

## 3. Program-level checks (`program()`)

- A `main` must exist, must take no parameters, and must return `int`.
- Every declared function must be defined. A call must follow a prototype or definition of its function.
- A repeated prototype or definition must match the earlier declaration's return type, parameter types, and array flags; parameter names may differ.
- A global variable and a function may have the same name. `f = ...` assigns the variable and `f(...)` calls the function.
- Parse errors report the line the lexer has reached, which can be one line past the offending token when that token ends a line. Errors found after parsing (validation and code generation, for example a void call used as a value) report the position where parsing stopped, not the offending line.
- `callArguments()` checks call arity, argument kinds (scalar or array), and array element types against the callee's declared signature. A `char *` parameter accepts a `char *` variable or a char array, and other parameters reject `char *` variables.
- `char *` variables (`TYPE_CHARPTR`) are 4-byte scalars holding an address. `declaratorType()` consumes the `*` per declarator, so `char *p, q;` makes only `p` a pointer. `int *` variables (`TYPE_INTPTR`) work the same way, and `char **` is a syntax error. `p[i]` and `*e` are both `ARRAY_GET` nodes; `*e` uses index 0. For `p[i]`, `o3` holds the pointer node, and `cElementAddress()` adds the pointer value to the index with no scaling. `isPointerExpr()` is true for a `char *` variable, `++`/`--` on one, or `+`/`-` built left to right from one, with an int operand on the other side (the int may be on the left of `+` only). `isArrayPointerExpr()` covers `buf+n` built from a char array, which stays an int-context address and becomes a `char *` only where one is expected. `checkPointerUses()` and `checkPointerValue()` allow these values as an assignment to a `char *` variable (including 0), as a `char *` or syscall argument, as an index base, as a statement such as `p++;`, and as an operand of a pointer comparison. Pointer arithmetic is a plain 32-bit `ADD`/`SUB` with no scaling for `char *`. For `int *` (`requiresIndexScaling()`), the int operand is scaled by 4, and `++`/`--` step by 4 (`increment()`).
- `checkArrayRefs()` rejects array references anywhere except as direct array arguments, as operands of `+` or `-`, or as the value stored into a pointer variable (for example `char *p = arr;`).
- `prog->o1` is set to `main`'s body.

Strings are lexed into `stringValues[]`, then materialized during parsing. `allocateStringLiteral()` reserves anonymous global char storage laid out as `[chars..., 0]` and writes it directly into `mem[]`.
String literals are permitted only as array arguments or global array initializers. Explicitly sized string-initialized arrays must fit all characters and the terminating zero.

## 4. Code generation (`c()` walks the AST)

The output is x86 machine code written to `mem[]` from `CODE_BASE` (0x08448000) upward. Each instruction uses its real Intel encoding, so the same bytes run in the VM or go into an executable unchanged. Only the subset listed below is emitted. Code generation is done in one pass over the AST, with forward jumps and calls patched afterward.

The code starts with an entry stub that calls `main` and passes its result to the exit system call:

```
call main        ; E8 rel32, patched by patchCalls()
mov ebx, eax     ; exit status
mov eax, 1       ; sys_exit
int 0x80
```

Each function is emitted in index order. Its shape is:

```
push ebp
mov ebp, esp
push 0           ; one per local and one per 'register' local, which zeroes them
...
mov [ebp+disp32], ebx   ; save each register used by a 'register' local (ebx, esi, edi)
mov ebx, 0              ; then zero those registers
<body>
mov eax, 0       ; if the body can fall off the end, it returns 0
mov ebx, [ebp+disp32]   ; epilogue: restore the saved registers
leave
ret
```

Instructions used by the generator:

| Construct | Emitted code |
|---|---|
| Constant | `mov eax, imm32` |
| Parameter or local read or write | `mov eax, [ebp+disp32]` / `mov [ebp+disp32], eax`. A 'register' local is a register operand instead, for example `mov eax, ebx` / `mov ebx, eax`. |
| Constant assigned to a variable | `mov dword [ebp+disp32], imm32` (`C7 /0`), or `mov dword [addr32], imm32` for a global `int` or pointer. A `char` global takes the general path. |
| Global `int` read or write | `mov eax, [addr32]` / `mov [addr32], eax` (absolute address, no base register) |
| Global `char` read or write | `movzx eax, byte [addr32]` / `mov [addr32], al` |
| Array element (read) | Evaluate the index into `eax`. For an `int` array, `shl eax, 2`. For a global array, `add eax, imm32` (the base address). For an array passed as a parameter, `mov ecx, eax`, load the base into `eax` from `[ebp+disp32]`, then `add eax, ecx`. Then `mov eax, [eax]`, or `movzx eax, byte [eax]` for `char`. |
| Array element (store) | Compute the address as above, `push eax`, evaluate the value into `eax`, `pop ecx`, then `mov [ecx], eax` (or `mov [ecx], al`) |
| Binary `+ - *` | Left operand to `eax`, `push eax`, right operand to `eax`, `mov ecx, eax`, `pop eax`, then `add`, `sub`, or `imul eax, ecx` |
| `/` and `%` | The operands as above, then `cdq` and `idiv ecx`. `%` finishes with `mov eax, edx`. |
| Binary `& \| ^` | The operands as above, then `and`, `or`, or `xor eax, ecx` |
| Binary `<<` and `>>` | The operands as above, then `shl eax, cl` (`D3 /4`) or `sar eax, cl` (`D3 /7`). The VM masks the count to 5 bits, like x86. |
| `&&` and `\|\|` | Evaluate the left operand, `test eax, eax`, then `je` (for `&&`) or `jne` (for `\|\|`) past the right operand. Otherwise evaluate the right operand. Finish with `test eax, eax` and `setne al`, `movzx eax, al`, so the result is 0 or 1. |
| Unary `~` | The operand into `eax`, then `not eax` (`F7 /2`) |
| Comparison | The operands as above, then `cmp eax, ecx`, `setcc al`, `movzx eax, al` (`setl`, `setg`, `setle`, `setge`, `sete`, `setne`) |
| Increment or decrement | Load, `add eax, imm32` (negative for `--`), `movzx eax, al` for `char`, then store. Post-increment `push`es the old value and `pop`s it back, so the value is the old one. |
| Byte conversion | `movzx eax, al` |
| Control flow | `test eax, eax`, then `jz` or `jnz rel32` (`0F 84` / `0F 85`). `while` and `do` use `jmp rel32` for the back edge. Forward targets are holes patched by `fix()`. |
| Call | Each argument is evaluated and pushed, then `call rel32`, then `add esp, 4*n` to remove the arguments. The result is in `eax`. |
| Return | Evaluate the value into `eax`, restore the saved registers, then `leave` and `ret`. A bare `return;` is a compile error. |
| Built-in `syscall(n, ...)` | `push ebx`, `esi`, `edi`, `ebp`, push each argument (padded with `push 0` to 7), pop into `ebp`, `edi`, `esi`, `edx`, `ecx`, `ebx`, `eax`, `int 0x80`, `pop ebp`, then `pop edi`, `esi`, `ebx`. The result is in `eax`. |
| Program end | Entry stub as above |

Notable generation details:

- Every expression leaves its value in `eax`. Statements leave the stack as they found it, so `push`/`pop` pairs stay inside a single expression.
- A call's arguments stay on the stack until the call returns, when `add esp, 4*n` removes them.
- Forward jumps and calls are emitted as holes (4-byte fields) and patched once the target is known. `WHILE` and `DO` back edges are emitted with their known target.
- Constant-only arithmetic and comparisons are folded at compile time by the parser's `gen()`. Division and modulo by zero are not folded, so they still fail at runtime.
- Call targets are unknown when the call is emitted, so each call is recorded in `callFixups[]`. `patchCalls()` fills in each `rel32` after all functions are generated.
- Jump and call displacements are `rel32`, measured from the end of the 4-byte field. `fix()` computes them.
- Frame layout: a parameter `i` of `n` is at `[ebp+8+4*(n-1-i)]`, because the caller pushes arguments left to right. Local `j` is at `[ebp-4*(j+1)]`. The saved registers for 'register' locals follow the locals, at `[ebp-4*(numLocals+i+1)]`.
- 'register' locals (at most three, `int` only) live in `ebx`, `esi`, and `edi`. Their frame slots are still reserved, but the code addresses them as registers. The caller's values are saved in the frame and restored on return. `syscall` saves `ebx`, `esi`, and `edi` because its pops overwrite them.
- Operands are 4-byte values in little-endian byte order, which is native on x86.
- Every value is a 32-bit `int`. `char` values are 0..255. Char locals and parameters take a 4-byte slot. Char globals and array elements take one byte of memory.
- `emit` is a library function in `lib/io.mc`. It calls `syscall(4, 1, ...)` (`write`, number 4, on fd 1), so its output goes to stdout. The VM implements `exit` (1), `read` (3), `write` (4), `open` (5), `close` (6), and `unlink` (10), returning `-errno` on failure as the kernel does. `fopen`, `fclose`, `fread`, and `fwrite` in `lib/util.mc` wrap `open`, `close`, `read`, and `write`.
- An array name may be one operand of `+` or `-`, giving an integer address (`name+1` is the address of the second element). The integer operand is scaled by the element size, so for an `int` array `a+1` is 4 bytes past `a`, as in C. Two array operands, or an array on the right of `-`, are errors. Because the result is an integer, it can be passed to `syscall` but not to a parameter declared as an array. Strings are NUL-terminated, so library functions such as `strlen` scan for the zero.

## 5. The memory image

One array, `mem[MEM_BYTES]`, holds everything. Addresses are real 32-bit addresses starting at `LOAD_BASE` (0x08048000, the usual base of a 32-bit Linux executable). `MEM_AT(addr)` maps an address to its byte in `mem[]`, and the VM and code generator use it for every access.

| Region | Address | Contents |
|---|---|---|
| Globals | `LOAD_BASE + ELF_HEADER_BYTES` .. `LOAD_BASE + numGlobalBytes` | Initialized global `int` and `char` storage, string literals, and array data. The first `ELF_HEADER_BYTES` (0x80) of the global area hold the ELF headers in a native executable and are unused in the VM. Zero-filled globals sit at the top of the global area, below `CODE_BASE`, growing down from `LOAD_BASE + MAX_GLOBAL_BYTES`. The C runtime zero-initializes this array. |
| Code | `CODE_BASE` (0x08448000) .. `here` | The entry stub and the functions. `here` is the next free byte. |
| Stack | `CODE_TOP` .. `STACK_TOP` | Grows down from `STACK_TOP`. `esp` starts at `STACK_TOP`. |

The layout is set in [mc.h](/home/chris/code/mc/mc.h): `CODE_BASE` is `LOAD_BASE + MAX_GLOBAL_BYTES`, `CODE_TOP` is `CODE_BASE + MAX_CODE`, `STACK_TOP` is `CODE_TOP + STACK_BYTES`, and `MEM_BYTES` is `STACK_TOP - LOAD_BASE`.

`-o <exe>` writes the globals and code as a Linux 32-bit ELF executable (`saveExecutable()` in [mc.c](/home/chris/code/mc/mc.c)). The file has two `PT_LOAD` segments:
- A data segment, read and write, at file offset 0 and `LOAD_BASE`. Its file bytes are the ELF and program headers (the first `ELF_HEADER_BYTES`, 0x80), then the initialized globals, string literals, and arrays. Its memory size is `MAX_GLOBAL_BYTES`, so the rest of the global area is zero-filled at load time and not stored in the file. Uninitialized globals and arrays are placed in that zero-filled part, so they cost no file space.
- A text segment, read and execute, at `CODE_BASE`, placed at the next page boundary after the data.

The headers share the data segment's first page, so the ELF headers are mapped at `LOAD_BASE` but no global is at `LOAD_BASE` itself. The code is never written at run time, and the globals are never executed, so no segment is both writable and executable. The entry point is `CODE_BASE`, where the entry stub calls `main` and exits. The file is marked executable. No relocation is needed, because the code uses absolute addresses that already match the load address.

String literals are stored in the writable data segment, not in code, so a program can modify them. Each occurrence of a literal in the source gets its own copy, with no sharing between identical strings. The VM does not enforce this split: it uses one `mem[]` array and checks only the address range, so a store into the code area succeeds in the VM even though the ELF code segment is read-only.

Running the executable natively uses the kernel's `esp` and stack size, so `STACK_BYTES` and the VM's runtime checks do not apply. An out-of-range access or deep recursion is a segfault, and `INT_MIN / -1` raises SIGFPE instead of `-divide overflow-`. `make test-exe` builds `unit-tests.mc` into an executable, runs it, and checks its output against the VM run.

The `-l` listing gives each instruction's address, its bytes, and its mnemonic, with a label line before each function. The disassembler in [mc-vm.c](/home/chris/code/mc/mc-vm.c) decodes only the encodings the code generator emits. `objdump` reads the same bytes as a cross-check. The executable has no section headers, so take the code from its text segment (the `R E` load segment shown by `readelf -l`) and disassemble it at `CODE_BASE`:

```
readelf -l out.exe                  # note the Offset and FileSiz of the R E segment
dd if=out.exe bs=1 skip=<offset> count=<filesz> of=code.bin
objdump -D -b binary -m i386 -M intel --adjust-vma=0x08448000 code.bin
```

Values in `mem[]` are read and written with `loadInt()` and `storeInt()`, which check each address (see [6. Runtime checks](#runtime-checks)).

## 6. How the VM runs

`run()` in `mc-vm.c` is an x86 decoder and interpreter for the subset in section 4. It has no loader or relocation step. It runs the code at `CODE_BASE` in `mem[]`, starting with the entry stub.

### Machine state

| State | Declaration | Purpose |
|---|---|---|
| Registers | `struct cpu_s`, `reg[8]` | `eax` through `edi`, using the x86 numbering. `esp` starts at `STACK_TOP`. |
| Program counter | `pc` | Address of the next instruction in `mem[]`. |
| Flags | `flagA`, `flagB` | The operands of the last `cmp` or `test`. Conditions are evaluated from these two values. Arithmetic does not set flags. |
| Memory | `mem[MEM_BYTES]` | Globals, code, and the stack, as in section 5. |

### Dispatch loop

- `run()` reads one opcode byte at `pc` and decodes it with a `switch`.
- Two-byte opcodes start with `0F`: `0F 8x` is a conditional jump, `0F 9x` is `setcc`, `0F AF` is `imul`, and `0F B6` is `movzx`.
- `C7 /0` is `mov r/m32, imm32`, used for constant stores. It is the only `C7` form the generator emits.
- Instructions with a ModRM byte are decoded by `decodeModRM()`. One ModRM case handles several operand forms, so the switch needs one case per opcode, not per operand form.
- Supported ModRM forms are `[reg]` (mod 00), `[disp32]` (mod 00, rm 101), `[reg+disp32]` (mod 10), and register-direct (mod 11). SIB (rm 100) and `disp8` (mod 01) are rejected with an `-unsupported x86 addressing-` error that names the form. The generator does not emit them.
- Byte-register operands are limited to `al`, `cl`, `dl`, and `bl` (registers 0 to 3). Others are rejected.

### Calls and returns

- `call rel32` pushes the return address and jumps. `ret` pops it.
- `push ebp` and `mov ebp, esp` set up the frame, and `leave` restores it, as in the x86 convention.
- `push` and `call` check that `esp` stays above `CODE_TOP`, so a deep recursion fails with `-stack overflow-`.

### Built-in services

`int 0x80` is the system call interface. Only these calls are supported:

- `eax = 1` is `exit`, with the status in `ebx`. `run()` returns that status.
- `eax = 3` is `read`, from the fd in `ebx` into the buffer at `ecx`, for `edx` bytes.
- `eax = 4` is `write`. Any fd is passed to the host's `write`, so the bytes go to that descriptor.
- `eax = 5` is `open`, `eax = 6` is `close`, and `eax = 10` is `unlink`. Each goes to the host with the same arguments.

Any other call stops with `-unsupported system call N-`, where N is the number in `eax`. Syscall numbers are the Linux i386 ones. A native executable from `-o` makes the same `int 0x80` calls directly to the kernel.

### Runtime checks

- Every load and store checks its address against `LOAD_BASE` .. `STACK_TOP`, so an address outside the memory image fails with `-bad memory address N-`. That range includes the code and stack, so a wild pointer into them is not caught. Instruction fetches are checked against the same range.
- `esp` may not drop below `CODE_TOP`, so a runaway recursion fails with `-stack overflow-`.
- `idiv` stops on a zero divisor with `-divide by zero-`, which covers both `/` and `%`. It also checks for quotient overflow (`-divide overflow-`).
- Unsupported instructions, operands, condition codes, and system calls stop with a message that names the opcode or field.


## 7. Limitations

- **Fixed limits.**
  - `ID_NAME_LENGTH` is 24. Used for variable, parameter, local, and function names.
  - `MAX_CODE` is 131072 bytes of machine code.
  - `MAX_NODES` is 16384 AST nodes.
  - `MAX_FUNCTIONS` is 1024 functions.
  - `MAX_GLOBAL_NAMES` is 1024 global variable names.
  - `MAX_GLOBAL_BYTES` is 4194304 bytes, shared by `int` and `char` globals.
  - `MAX_STRING_LENGTH` is 1024 characters.
  - `MAX_PATH_LENGTH` is 64 chars.
  - `MAX_INCLUDE_DEPTH` is a stack for 16 files.
  - `MAX_INCLUDED_FILES` is 128 files.
  - `MAX_CALL_FIXUPS` is the same as `MAX_NODES`.
  - `MAX_LOCALS` is 32 per function.
  - `MAX_PARAMETERS` is 32 per function.
  - `STACK_BYTES` is 65536 bytes of stack, shared by the call frames and the pushed operands.

- **Local variables.** Locals are scalars only. A local array declaration (`char p[] = ...;`) is rejected with `-local array initialization not supported-`, so arrays must be global or passed as parameters.
- **Register locals.** At most `MAX_PINNED` (3) `register int` locals per function, and they must be non-pointer, non-array `int`s.
