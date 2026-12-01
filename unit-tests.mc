// Unit tests for the min-c compiler and VM.
// Each check prints "name: ok" or "name: FAIL"; the last line prints the failure count.

#include "lib/util.mc"
#include "lib/util.mc" // a file included twice is read once

int failures, passes;
int gZero, gA, gB;
int gInit = 7, gInitNeg = -3, gInitExpr = 2 * 3 + 1;
char gByteInit = 258, gByteNeg = -1;
char gByte, gBytes[] = "abc";
char gByteCount = 255;
int gArr[4];
char gStr[] = "abc";
char gPad[10] = "hi";
char gEmpty[] = "";
char gEsc[] = "\n\t\\\"";
int gCounter;
int gInc;
char gEsc2[] = "\r\e\'";
char gEsc3[] = "a\0b";
char gCat[8] = "ab";
char gLong[] = "abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz";
int globalInt, anotherGlobal, leading2, upperCase;
int charCode, newlineCode, escapeCode, quoteCode, backslashCode, outputCode, modResult;
int globalArr[10], nums[5];
char cat[10] = "cat";
char emptyString[] = "";
char pointerBuf[8] = "xyz";
char gPtrSource[] = "src";
char *gStrPtr = "pointer";
char *gPtrCopy = gPtrSource;
char escapedString[] = "A\n\"\\\0";
char greeting[] = "\ncat";
int gBigPad[40000];
int gAfterBig = 9;
char gBigBytes[40000];
char gAfterBytes = 3;
int gWide = 70000;
int gBefore[2];
char gBetween[3];
int gAfter[2];

int check(char *name, int ok) {
    print(name);
    if (ok) { print(": ok\n"); passes++; }
    else { print(": FAIL\n"); failures++; }
}

char passByte(char value) { return value; }
int promoteByte(char value) { return value; }
char narrowByte(int value) { return value; }
char arrayByte(char *values, int index) { return values[index]; }
int updateByteArray(char *values) { values[2] = 'Z'; }
char prototypedByte(int value);
char prototypedByte(int value) { return value; }
char setByteGlobal() { gByte = 9; return 3; }

// Global storage and string initializers.
int testGlobals() {
    check("global scalar is zero-initialized", gZero == 0);
    check("global array is zero-initialized", gArr[3] == 0);
    gA = 4;
    gB = gA + 1;
    check("multiple declarators are independent", gB == 5);
    check("inferred string first character", gStr[0] == 'a');
    check("string last character", gStr[2] == 'c');
    check("string terminator", gStr[3] == 0);
    check("sized string first character", gPad[0] == 'h');
    check("sized string second character", gPad[1] == 'i');
    check("sized string padded with zero", gPad[9] == 0);
    check("empty string terminator", gEmpty[0] == 0);
    check("newline escape", gEsc[0] == '\n');
    check("tab escape", gEsc[1] == '\t');
    check("backslash escape", gEsc[2] == '\\');
    check("quote escape", gEsc[3] == '"');
    check("escape string terminator", gEsc[4] == 0);
    check("int global scalar initializer", gInit == 7);
    check("negative int global initializer", gInitNeg == -3);
    check("constant expression global initializer", gInitExpr == 7);
    check("byte global initializer narrows", gByteInit == 2);
    check("negative byte global initializer wraps", gByteNeg == 255);
    gBigPad[39999] = 4;
    check("int global far into global memory is addressable", gBigPad[39999] == 4);
    check("int global far into global memory does not alias lower ones", gBigPad[14463] == 0);
    check("int global far into global memory keeps its value", gAfterBig == 9);
    gBigBytes[39999] = 200;
    check("byte global above byte 32767 is addressable", gBigBytes[39999] == 200);
    check("byte global above byte 32767 does not alias lower bytes", gBigBytes[14463] == 0);
    check("byte global above byte 32767 keeps its value", gAfterBytes == 3);
    check("int global holds a value above 16 bits", gWide == 70000);
    gBefore[1] = 111;
    gBetween[2] = 7;
    gAfter[0] = 222;
    check("byte write does not clobber preceding int array", gBefore[1] == 111);
    check("int write does not clobber following int array", gAfter[0] == 222);
    check("byte element between int arrays keeps its value", gBetween[2] == 7);
}

// Integer and character literals, unary minus.
int testLiterals() {
    check("decimal boundary 127 to 128", 127 + 1 == 128);
    check("decimal boundary 32767 to 32768", 32767 + 1 == 32768);
    check("large decimal literal", 65536 + 1 == 65537);
    check("char A", 'A' == 65);
    check("char newline", '\n' == 10);
    check("char carriage return", '\r' == 13);
    check("char tab", '\t' == 9);
    check("char NUL", '\0' == 0);
    check("char alarm", '\a' == 7);
    check("char backspace", '\b' == 8);
    check("char vertical tab", '\v' == 11);
    check("char form feed", '\f' == 12);
    check("char escape", '\e' == 27);
    check("char backslash", '\\' == 92);
    check("char single quote", '\'' == 39);
    check("char double quote", '"' == 34);
    check("unlisted escape is its character", '\q' == 'q');
    check("unary minus", -5 == 0 - 5);
    check("double unary minus", - -5 == 5);
    check("unary minus on parenthesized sum", -(3 + 4) == 0 - 7);
}

int testByteTypes() {
    char local, another;
    check("byte global is zero-initialized", gByte == 0);
    gByte = 258;
    check("byte global assignment narrows", gByte == 2);
    local = 258;
    check("int assignment narrows to byte", local == 2);
    local = 259;
    check("byte assignment stores converted value", local == 3);
    another = 255;
    check("byte conversion uses unsigned 8-bit values", another == 255);
    check("byte conversion wraps negative int", narrowByte(0 - 1) == 255);
    check("byte parameter converts int argument", passByte(258) == 2);
    check("byte promotes when passed to int parameter", promoteByte(255) == 255);
    check("byte return converts int result", narrowByte(255) == 255);
    check("byte arithmetic promotes to int", another + 2 == 257);
    gBytes[2] = 258;
    check("byte array stores narrow values", gBytes[2] == 2);
    gBytes[3] = 255;
    check("byte array reads unsigned value", gBytes[3] == 255);
    check("byte array parameter reads elements", arrayByte(gBytes, 3) == 255);
    updateByteArray(gBytes);
    check("byte array parameter writes elements", gBytes[2] == 'Z');
    check("string literal passed to byte array parameter",
          arrayByte("abc", 0) == 'a');
    check("byte prototype with int argument", prototypedByte(258) == 2);
    setByteGlobal();
    check("byte function call as statement", gByte == 9);
}

int testArithmetic() {
    check("addition", 7 + 3 == 10);
    check("subtraction", 7 - 3 == 4);
    check("multiplication", 7 * 3 == 21);
    check("division", 7 / 3 == 2);
    check("modulo", 7 % 3 == 1);
    check("division truncates toward zero", -7 / 2 == -3);
    check("modulo sign follows dividend", -7 % 3 == -1);
    check("left-to-right subtraction", 10 - 4 - 3 == 3);
    // sum() has no precedence; operators apply left to right.
    check("operators evaluate left to right", 2 + 3 * 4 == 20);
    check("bitwise and", (12 & 10) == 8);
    check("bitwise or", (12 | 10) == 14);
    check("bitwise xor", (12 ^ 10) == 6);
    check("bitwise not", ~0 == -1);
    check("bitwise not binds to its term", ~2 + 1 == -2);
    check("bitwise operators evaluate left to right", (6 | 1 & 2) == 2);
    check("parentheses override order", 2 + (3 * 4) == 14);
}

int testComparisons() {
    int x, y, hits, count;
    check("less than true", 3 < 4);
    check("less than false", (4 < 3) == 0);
    check("greater than true", 4 > 3);
    check("greater than false", (3 > 4) == 0);
    check("less or equal true", 3 <= 4);
    check("less or equal at equal", 4 <= 4);
    check("less or equal false", (5 <= 4) == 0);
    check("greater or equal true", 4 >= 3);
    check("greater or equal at equal", 4 >= 4);
    check("greater or equal false", (3 >= 4) == 0);
    check("equal true", 5 == 5);
    check("equal false", (5 == 6) == 0);
    check("not equal true", 5 != 6);
    check("not equal false", (5 != 5) == 0);
    check("comparison results are 0 or 1", (1 < 2) + (2 < 3) == 2);
    check("comparison of sums", 1 + 1 < 2 + 1);
    x = 4; y = 4; hits = 0;
    if (x <= y) { hits = hits + 1; }
    if (x >= y) { hits = hits + 1; }
    if (x <= y - 1) { hits = hits + 10; }
    if (x >= y + 1) { hits = hits + 10; }
    check("runtime <= and >= in if", hits == 2);
    count = 0;
    while (count <= 3) { count = count + 1; }
    check("while with <=", count == 4);
    count = 9;
    do { count = count - 1; } while (count >= 5);
    check("do with >=", count == 4);
    check("runtime <= and >= as values", ((x <= y) + (x >= y) + (x <= y - 1)) == 2);
}

int testAssignment() {
    gA = 5;
    check("assignment stores its value", gA == 5);
    gB = 9;
    gA = gB;
    check("assignment copies a variable", gB == 9);
    check("assignment from a variable", gA == 9);
    gArr[1] = 7;
    check("array element assignment", gArr[1] == 7);
    gArr[2] = 3;
    gArr[0] = gArr[2];
    check("array element copied from element", gArr[0] == 3);
    check("array index expression", gArr[1 + 1] == gArr[2]);
}

int testControlFlow() {
    int i, n, r = 0, a, b;
    if (1) r = 1;
    check("if true", r == 1);
    r = 0;
    if (0) r = 1;
    check("if false", r == 0);
    if (0) r = 1; else r = 2;
    check("if else takes else", r == 2);
    a = 1; b = 0; r = 0;
    if (a) if (b) r = 1; else r = 2;
    check("else binds to nearest if", r == 2);
    r = 0;
    if (1) ; else r = 9;
    check("empty statement", r == 0);
    { { r = 3; } }
    check("nested blocks", r == 3);
    i = 0; n = 0;
    while (i < 10) { n = n + (++i); }
    check("while loop sums 1 to 10", n == 55);
    n = 0;
    while (0) n = 1;
    check("while with false condition", n == 0);
    n = 0;
    do n++; while (0);
    check("do while runs once", n == 1);
    i = 0; n = 0;
    do { n = n + (++i); } while (i < 3);
    check("do while loop", n == 6);
}

int add(int a, int b) { return a + b; }
int sub(int a, int b) { return a - b; }

int maybeSet(int value) {
    if (value) { return 0; }
    gCounter = 1;
}

int countAndReturn() {
    gCounter++;
    return 7;
}

int bump(int x) { return ++x; }

int fact(int n) {
    if (n < 2) { return 1; }
    return n * fact(n - 1);
}

int firstOver(int limit) {
    int i = 0;
    while (i < 100) {
        if (++i > limit) { return i; }
    }
    return 0;
}

// Calls to a function defined later in the file, through a prototype.
int twice(int x);
int forwardCallee(int x);
int forwardCaller() { return forwardCallee(4); }
int forwardCallee(int x) { return x * 10; }

// Global declared after functions.
int gLate;

int testFunctions() {
    int n;
    check("argument order", sub(10, 3) == 7);
    check("nested calls", sub(add(5, 5), 3) == 7);
    gCounter = 0;
    maybeSet(1);
    check("void early return skips rest", gCounter == 0);
    maybeSet(0);
    check("void body runs without return", gCounter == 1);
    gCounter = 0;
    countAndReturn();
    check("int call as statement", gCounter == 1);
    check("int call as value", countAndReturn() == 7);
    n = 3;
    check("parameter passed by value", bump(n) == 4);
    check("caller variable unchanged", n == 3);
    check("recursion", fact(5) == 120);
    check("return from inside loop", firstOver(5) == 6);
    check("forward reference", forwardCaller() == 40);
    gLate = 3;
    check("global declared after functions", gLate == 3);
}


int fill(int arr[], int count) {
    int i = 0;
    while (i < count) { arr[i] = twice(i++); }
}

int sum(int arr[], int count) {
    int i = 0, total = 0;
    while (i < count) { total = total + arr[i++]; }
    return total;
}

int sumForward(int arr[], int count) { return sum(arr, count); }
int firstChar(char *s) { return s[0]; }
int put(int index, int *arr, int value) { arr[index] = value; }

int testArrays() {
    fill(gArr, 4);
    check("array parameter writes caller array", gArr[3] == 6);
    check("array parameter reads caller array", sum(gArr, 4) == 12);
    check("array parameter forwarded", sumForward(gArr, 4) == 12);
    put(2, gArr, 9);
    check("array parameter after scalar", gArr[2] == 9);
    check("string literal as array argument", firstChar("xyz") == 'x');
    check("string literal length", strlen("hello") == 5);
    check("long string length above 255", strlen(gLong) == 260);
    check("long string last character", gLong[259] == 'z');
    strcatc(gCat, 'c');
    check("strcatc appends a character", strlen(gCat) == 3);
    check("strcatc character is at index 2", gCat[2] == 'c');
    check("strcatc keeps terminator", gCat[3] == 0);
}

// emit() prints the newline and returns the byte written.
int testEmit() {
    check("emit returns written byte", emit('*') == '*');
}

// syscall() returns the system call's result. A write of zero bytes returns 0.
int testSyscall() {
    check("syscall write of zero bytes returns 0", syscall(4, 1, emitBuf, 0) == 0);
}

char ioOut[2], ioIn[8];

// fopen/fwrite/fclose/fread round-trip a file. A missing file gives a negative result.
int testFileIO() {
    char *nm = "unit-tests.dat";
    ioOut[0] = 'm'; ioOut[1] = 'c';
    int fd = fopen(nm, 577);
    check("fopen for writing returns a descriptor", fd >= 0);
    check("fwrite returns the byte count", fwrite(fd, ioOut, 2) == 2);
    check("fclose returns 0", fclose(fd) == 0);
    fd = fopen(nm, 0);
    check("fopen for reading returns a descriptor", fd >= 0);
    check("fread returns the byte count", fread(fd, ioIn, 8) == 2);
    check("fread returns the written bytes", ioIn[0] == 'm' && ioIn[1] == 'c');
    fclose(fd);
    fdelete(nm);
    check("fopen of a missing file returns a negative errno", fopen(nm, 0) < 0);
}

char aliasName[] = "chris";
int aliasInts[3];

int setFirstChar(char *str) { str[2] = 'Z'; }
int aliasGet(int *arr, int i) { return arr[i]; }

// A pointer can be assigned from an array and dereferenced to access and modify the array.
int testLocalAlias() {
    char *p = aliasName;
    p[2] = 'C';
    check("pointer to array allows writes through the pointer", aliasName[2] == 'C');
    check("pointer reads match array contents", p[2] == 'C');
    setFirstChar(aliasName);
    check("pointer passed to function allows array modification", aliasName[2] == 'Z');
    int *xi = aliasInts;
    xi[1] = 42;
    check("int pointer to array allows writes through the pointer", aliasInts[1] == 42);
    check("int pointer passes to function allowing array access", aliasGet(xi, 1) == 42);
    check("array can be passed to function expecting int pointer", aliasGet(aliasInts, 1) == 42);
    int *xk = aliasInts;
    xk++;
    check("int pointer ++ steps one int", *xk == 42);
    xk--;
    check("int pointer -- steps back one int", xk[0] == 0 && *(xk + 1) == 42);
}

int pointerSum(char *s) {
    int i = 0, n = 0;
    while (s[i]) { n = n + s[i]; i++; }
    return n;
}

int fillPointer(char *dst, char v) {
    dst[0] = v;
    dst[1] = 0;
    return 0;
}

int testPointers() {
    char *p = pointerBuf;
    check("char * local reads an array", p[1] == 'y');
    p[1] = 'Q';
    check("char * local writes the array", pointerBuf[1] == 'Q');
    int i = 2;
    check("char * indexed by a variable", p[i] == 'z');
    check("char * global from a string", gStrPtr[0] == 'p');
    check("char * global from a global array", gPtrCopy[1] == 'r');
    gPtrCopy[0] = 'S';
    check("char * global writes the array", gPtrSource[0] == 'S');
    char *q;
    q = p;
    check("char * assigned from a char *", q[1] == 'Q');
    q = "abc";
    check("char * assigned from a string", q[2] == 'c');
    char *r = p + 1;
    check("char * = char * + int", r[0] == 'Q');
    r = r + 1;
    check("char * = char * + int, advancing", r[0] == 'z');
    r = r - 2;
    check("char * = char * - int, retreating", r[0] == 'x');
    char *t = p + 1 + 1;
    check("char * + int + int", t[0] == 'z');
    check("char * + int passed as a char * argument", pointerSum(p + 1) == 'Q' + 'z');
    p = p + 1;
    check("char * = p + 1 advances p", p[0] == 'Q');
    p = p - 1;
    check("char * = p - 1 restores p", p[0] == 'x');
    char *w = p + 1;
    w[0] = 'W';
    check("writes through a char * + int", pointerBuf[1] == 'W');
    w[0] = 'Q';
    char *m, c = 'k', *n = "nn";
    check("char after char * in a declaration is a char", c == 'k');
    check("char * after a char in a declaration", n[1] == 'n');
    p[0] = 300;
    check("char * elements are bytes", p[0] == 44);
    check("char * passed a string", pointerSum("ab") == 'a' + 'b');
    fillPointer(p, 'Z');
    check("char * parameter writes the caller's array", pointerBuf[0] == 'Z' && pointerBuf[1] == 0);
    m = pointerBuf;
    check("char * parameter receives the same address", m[0] == 'Z');
    char *nul = 0;
    check("char * = 0 is a null pointer", nul == 0);
    check("char * compares unequal to 0 once set", pointerBuf != 0);
    char *u = pointerBuf;
    u++;
    check("char * postfix ++ steps one byte", u == pointerBuf + 1);
    ++u;
    check("char * prefix ++ steps one byte", u == pointerBuf + 2);
    u--;
    check("char * postfix -- steps back one byte", u == pointerBuf + 1);
    check("char * < char * orders by address", pointerBuf < u && (u < pointerBuf) == 0);
    check("*p reads the first element", *pointerBuf == 'Z');
    *u = 'R';
    check("*p = e writes through a char *", pointerBuf[1] == 'R');
    char c1 = *u++;
    check("*p++ reads then advances", c1 == 'R' && u == pointerBuf + 2);
    int offset = 1;
    char *k = pointerBuf + offset;
    check("char array + variable is a char *", k == pointerBuf + 1);
    char *j = 1 + pointerBuf;
    check("1 + char array is a char *", j == k);
    check("*(p + 1) reads the next element", *(pointerBuf + 1) == 'R');
    k = 0;
    check("char * reassigned to 0", k == 0);
    return 0;
}

// Scalar constants: folded by the parser, so they need no storage.
const int kLimit = 10;
const int kDerived = kLimit * 3 + 1;
const char kByte = 300;
int testConstants() {
    check("int constant reads its value", kLimit == 10);
    check("constant folds from other constants", kDerived == 31);
    check("byte constant wraps to a byte", kByte == 44);
    int x = kLimit + 1;
    check("constant used in an expression", x == 11);
    check("constant used as a call argument", promoteByte(kByte) == 44);
}

int shadowConstant() { int kLimit = 3; return kLimit; }
int testConstantShadowing() {
    check("local shadows a constant", shadowConstant() == 3);
    check("constant is unchanged after shadowing", kLimit == 10);
}

int twice(int x) { return x * 2; }
int seven() { return 7; }
int seven();  // a matching prototype after the definition is accepted
int getAt(int arr[], int i) { return arr[i]; }
int incGlobal() { return ++gCounter; }

int ordered(int a, int b, int c, int d, int e, int f, int g, int h) {
    return a + (b * 10) + (c * 100) + (d * 1000) + (e * 10000) + (f * 100000) + (g * 1000000) + (h * 10000000);
}

int localsMix(int a, int b, int c) {
    int p, q;
    p = a + c;
    q = b * 2;
    return p * 100 + q;
}

int lateDecl(int x) {
    x = x + 1;
    int y;
    y = x * 2;
    return y;
}

int shadowLocal(int x) { int gA = x; return gA; }
int shadowParam(int gB) { return gB + 1; }
int shadowFuncParam(int twice) { return twice; }
int shadowFuncLocal() { int add = 4; return add; }

int depth(int n) {
    if (n < 1) { return 0; }
    return 1 + depth(n - 1);
}

// Defined after isEven, which calls it through a prototype.
int isOdd(int n);

int isEven(int n) {
    if (n == 0) { return 1; }
    return isOdd(n - 1);
}

int isOdd(int n) {
    if (n == 0) { return 0; }
    return isEven(n - 1);
}

int nestedReturn(int x) {
    if (x > 0) { while (1 == 1) { return x; } }
    return 0;
}

int sign(int x) {
    if (x < 0) { return -1; }
    else { if (x > 0) { return 1; } else { return 0; } }
}

int passTwo(int arr[]) { return sumForward(arr, 4); }
int passThree(int arr[]) { return passTwo(arr); }

int testCalls() {
    check("call inside binary expression", 1 + twice(2) == 5);
    check("two calls in one expression", twice(3) * twice(2) - twice(1) == 22);
    check("call with pending operand below", 100 - add(1, 2) == 97);
    check("nested calls as arguments", sub(add(1, twice(2)), twice(3)) == -1);
    gArr[1] = 5;
    check("array and scalar args with call", getAt(gArr, twice(0) + 1) == 5);
    gArr[twice(1)] = 9;
    check("call as array index in store", gArr[2] == 9);
    check("call as array index in load", gArr[twice(1)] == 9);
    check("call inside expression with loop exit", 1 + firstOver(3) == 5);
    check("eight arguments in order", ordered(1, 2, 3, 4, 5, 6, 7, 8) == 87654321);
    check("zero-argument call as value", seven() + seven() == 14);
    seven();
    check("zero-argument call as statement", seven() == 7);
    1 + 2;
    check("arithmetic expression statement", 1 + 2 == 3);
    gCounter = 0;
    while (incGlobal() < 3) { }
    check("call in loop condition", gCounter == 3);
    check("emit in argument list", twice(emit('\n')) == 20);
}

int localInits(int x) {
    int a = x, b = a + 1;
    char c = 300;
    return a + b + c;
}

int byteLocalFromParam(int x) { char b = x; return b; }

int initInLoop(int n) {
    int total = 0, i = 0;
    while (i < n) {
        int step = i * 2;
        total = total + step;
        i = i + 1;
    }
    return total;
}

int blockLocalDoesNotLeak() { int v = 5; { int v = 1; v = v + 1; } return v; }
int siblingBlocksReuseName() { int r = 0; { int w = 1; r = r + w; } { int w = 2; r = r + w; } return r; }
int shadowInBlock(int p) { { int p = 9; } return p; }

int testLocals() {
    check("local initializers see earlier declarators", localInits(1) == 47);
    check("byte local initializer narrows", byteLocalFromParam(300) == 44);
    check("negative byte local initializer wraps", byteLocalFromParam(-1) == 255);
    check("local initializer runs each loop pass", initInLoop(4) == 12);
    check("locals across statements", localsMix(1, 2, 3) == 404);
    check("declaration after statements", lateDecl(3) == 8);
    gA = 77;
    check("local shadows global", shadowLocal(5) == 5);
    check("block local does not leak", blockLocalDoesNotLeak() == 5);
    check("sibling blocks reuse a name", siblingBlocksReuseName() == 3);
    check("block local shadows parameter", shadowInBlock(4) == 4);
    check("global unchanged by shadowing local", gA == 77);
    check("parameter shadows global", shadowParam(4) == 5);
    check("parameter shadows function", shadowFuncParam(6) == 6);
    check("local shadows function", shadowFuncLocal() == 4);
}

int testRecursion() {
    check("factorial of 10", fact(10) == 3628800);
    check("deep recursion of 200 levels", depth(200) == 200);
    check("mutual recursion even true", isEven(10) == 1);
    check("mutual recursion odd true", isOdd(7) == 1);
    check("mutual recursion even false", isEven(7) == 0);
    check("return from nested while", nestedReturn(5) == 5);
    check("return from nested if false path", nestedReturn(0) == 0);
    check("sign negative", sign(-5) == -1);
    check("sign zero", sign(0) == 0);
    check("sign positive", sign(7) == 1);
}

int testLiterals2() {
    check("negative multiply", -3 * 4 == -12);
    check("negative divide", 12 / -4 == -3);
    check("large product", 200 * 300 == 60000);
    check("large constant arithmetic", 70000 - 1 == 69999);
    check("carriage return escape in string", gEsc2[0] == 13);
    check("escape e in string", gEsc2[1] == 27);
    check("escaped single quote in string", gEsc2[2] == 39);
    check("string terminator after escapes", gEsc2[3] == 0);
    check("NUL escape inside string", gEsc3[1] == 0);
    check("character after NUL escape", gEsc3[2] == 'b');
}

int testArrays2() {
    fill(gArr, 4);
    check("array parameter through three levels", passThree(gArr) == 12);
    gArr[0] = 1;
    gArr[3] = 2;
    check("first element of global array", gArr[0] == 1);
    check("last element of global array", gArr[3] == 2);
}

int longJumpLoop() {
    int i, n;
    i = 0;
    n = 0;
    while (i < 3) {
        i = i + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
    }
    return n;
}

int longJumpIf(int x) {
    int n;
    n = 0;
    if (x > 0) {
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
        n = n + 1; n = n + 1; n = n + 1; n = n + 1; n = n + 1;
    }
    return n;
}

int testLongJumps() {
    check("loop body over 127 bytes", longJumpLoop() == 60);
    check("if body over 127 bytes taken", longJumpIf(1) == 20);
    check("if body over 127 bytes skipped", longJumpIf(0) == 0);
}

int nop() {}

int returnEarly(int shouldReturn) {
    if (shouldReturn) { return 0; }
    globalInt = globalInt + 100;
}

int statementForms(int limit) {
    int i = 0;
    ;
    while (i < limit) i = i + 1;
    do i = i - 1; while (i > 0);
    if (i == 0) globalInt = globalInt + 1;
    if (i > 0) ; else globalInt = globalInt + 1;
}

int setGlobal() { globalInt = 42; }
int getGlobal() { return globalInt; }
int writeSecond(int value, int items[]) { items[1] = value; }
int identity(int x) { return x; }

int mul(int left, int right) { return left * right; }
int div(int left, int right) { return left / right; }

int sumTo(int n) {
    int total, i;
    total = 0;
    i = 1;
    while (i < n + 1) {
        total = total + i;
        i = i + 1;
    }
    return total;
}

int fib(int n) {
    n = n-1;
    if (n < 2) { return 1; }
    return (fib(n) + fib(n-1));
}

int arraySum(int values[], int count) {
    int total, i;
    total = 0;
    i = 0;
    while (i < count) {
        total = total + values[i];
        i = i + 1;
    }
    return total;
}

int setFirst(int items[], int value) {
    items[0] = value;
    return items[0];
}

int max2(int a, int b) {
    if (a > b) { return a; }
    else { return b; }
}

int parity(int x) {
    if (x < 0) { x = -x; }
    if (x == 0) { return 0; }
    return x % 2;
}

int isFalse(int value) { return value == 0; }

int modTest(int a, int b, int c) { return (a % b) == c; }
int bitAnd(int a, int b) { return a & b; }
int bitOr(int a, int b) { return a | b; }
int bitXor(int a, int b) { return a ^ b; }
int bitNot(int a) { return ~a; }
int shiftLeft(int a, int b) { return a << b; }
int shiftRight(int a, int b) { return a >> b; }
int gSideEffects;
int sideEffect(int value) { gSideEffects++; return value; }

int testProgramFlow() {
    int localA;
    int localB;
    int localC;
    int localD;
    int localE;
    int i, j;
    printNum(12345, 16); emit('\n');
    printNum(-12345, 10);

    globalInt = 7;
    globalArr[0] = 10;
    globalArr[1] = 20;
    globalArr[2] = 30;
    globalArr[3] = 40;
    localA = globalArr[0];
    writeSecond(8, globalArr);
    leading2 = (2 + 3) * 4;
    upperCase = -1;
    charCode = 'A';
    newlineCode = '\n';
    escapeCode = '\e';
    quoteCode = '\'';
    backslashCode = '\\';
    localA = strlen(greeting);
    localB = greeting[1];
    anotherGlobal = 7;
    globalInt = anotherGlobal;

    nop();
    returnEarly(1);
    setGlobal();
    localA = getGlobal();
    statementForms(3);
    print(greeting);
    print("\nthis is a test");
    outputCode = emit('!');
    print("\nhi there\n");

    localA = identity(123);
    localB = add(3, 4);
    localC = sub(9, 4);
    localD = mul(6, 7);
    localE = div(20, 5);

    anotherGlobal = localA + localB + localC + localD + localE + globalInt;

    print("sum to 10: "); printNum(sumTo(10), 10); emit('\n');
    localB = fact(5);

    nums[0] = 5;
    nums[1] = 10;
    nums[2] = 15;
    nums[3] = 20;
    nums[4] = 25;
    writeSecond(identity(2 + 1), nums);
    i = 0;
    nums[i] = nums[i] + 1;

    localA = setFirst(nums, 99);
    localB = arraySum(nums, 5);
    localC = max2(11, 7);
    localD = parity(13);

    i = 0;
    j = 0;
    while (i < 5) {
        j = j + nums[i];
        i = i + 1;
    }

    do {
        localE = localE + 1;
    } while (localE < 20);

    if (localC == 11) { localA = 1; }
    else { localA = 2; }

    if (localD < 2) { localB = localB + 1; }

    strcatc(cat, 's');
    print(cat); cr();

    check("addition", add(3, 4) == 7);
    check("subtraction", sub(9, 4) == 5);
    check("multiplication", mul(6, 7) == 42);
    check("division", div(20, 5) == 4);
    check("modulo", modTest(123, 100, 23));
    check("negative modulo", -7 % 3 == -1);
    check("runtime bitwise and", bitAnd(12, 10) == 8);
    check("runtime bitwise or", bitOr(12, 10) == 14);
    check("runtime bitwise xor", bitXor(12, 10) == 6);
    check("runtime bitwise not", bitNot(5) == -6);
    check("shift left", (3 << 4) == 48);
    check("shift right", (48 >> 4) == 3);
    check("arithmetic shift right keeps the sign", (-8 >> 1) == -4);
    check("runtime shift left", shiftLeft(3, 4) == 48);
    check("runtime arithmetic shift right", shiftRight(-8, 1) == -4);
    check("logical and is 0 or 1", (2 && 3) == 1);
    check("logical and with a zero is 0", (0 && 5) == 0);
    check("logical or is 0 or 1", (0 || 7) == 1);
    check("logical or of zeros is 0", (0 || 0) == 0);
    check("logical operators on comparisons", 1 < 2 && 3 > 2 || 0);
    gSideEffects = 0;
    check("&& skips the right side when the left is false", (0 && sideEffect(1)) == 0 && gSideEffects == 0);
    gSideEffects = 0;
    check("|| skips the right side when the left is true", (1 || sideEffect(0)) == 1 && gSideEffects == 0);
    gSideEffects = 0;
    check("&& evaluates the right side when the left is true", (1 && sideEffect(0)) == 0 && gSideEffects == 1);
    check("equality", 7 == 7);
    check("equality false", isFalse(7 == 8));
    check("inequality true", 7 != 8);
    check("inequality false", isFalse(7 != 7));
    check("character literal", charCode == 65);
    check("character escape", newlineCode == 10);
    check("escape character", escapeCode == 27);
    check("string length", strlen("ABC") == 3);
    check("string first character", greeting[1] == 'c');
    check("string terminator", greeting[4] == 0);
    check("empty string terminator", emptyString[0] == 0);
    check("global array reference", globalArr[1] == 8);
    check("recursive function fib(10)", fib(10) == 55);
    check("recursive function fact(5)", fact(5) == 120);
    check("while loop", j == 162);
    check("do while loop", localE == 20);
    check("if else", localC == 11);
    check("emit return", outputCode == '!');
    check("void side effects", getGlobal() == 44);
    check("void early return", getGlobal() == 44);
}

int mil(int n) { return n * 1000 * 1000; }

int testBenchmark() {
    int i, n;
    i = mil(10);
    while (i) { i--; }
    check("10 million iteration while loop completes", i == 0);
    i = 0;
    n = 0;
    do { i = i + (++n); } while (i < 1000);
    check("do while sums to 1000 in 45 passes", n == 45);
}

int incParam(int n) { return ++n; }
int incLocal() { int k = 3; k++; return --k; }
int incByte() { char b = 255; b++; return b; }
int decByte() { char b = 0; --b; return b; }

int testIncDec() {
    int old;
    gInc = 5;
    gInc++;
    check("postfix increment statement on global", gInc == 6);
    old = gInc++;
    check("postfix returns old value", old == 6);
    check("postfix updates global", gInc == 7);
    check("prefix returns new value", (++gInc) == 8);
    check("prefix decrement on global", (--gInc) == 7);
    check("decrement and increment on local", incLocal() == 3);
    check("increment on parameter", incParam(4) == 5);
    check("byte increment wraps", incByte() == 0);
    check("byte decrement wraps", decByte() == 255);
    gByteCount++;
    check("byte global increment wraps", gByteCount == 0);
    check("byte global prefix decrement wraps", (--gByteCount) == 255);
}

char pBuf[] = "abcdef", *xBuf="123456";
int fallsOff(int x) { if (x) { return 5; } }
int elseIfChain(int x) { if (x == 0) return 1; else if (x == 1) return 2; else return 3; }
int abcdefghijklmnopqrstuvw(int x) { return x + 1; }
char bothForms1(char *a, char *b) { return *a + b[1]; }
int  bothForms2(char *a, char *b) { return a[1] + *b; }

int regSum(int n) {
    register int i = 0;
    register int s = 0;
    while (i < n) { i++; s = s + i; }
    return s;
}
int regZero() { register int z; return z + 1; }
int regCallee(int v) { register int q = v * 2; return q; }
int regCaller(int v) { register int a = 5; int t = regCallee(v); return a * 100 + t; }
int regAcrossSyscall() {
    register int a = 11;
    register int b = 22;
    register int c = 33;
    return syscall(4, 1, pBuf, 0, 0, 0, 0) + a + b + c;
}

int testRegisterLocals() {
    check("register locals in a loop", regSum(10) == 55);
    check("register local starts at 0", regZero() == 1);
    check("register survives a call to a function that uses one", regCaller(3) == 506);
    check("register locals survive a syscall", regAcrossSyscall() == 66);
}

// Forms the other tests don't reach: a 23-character name, falling off the end, else-if, a pointer on the right of +, and a 7-argument syscall.
int testSupportedForms() {
    char *p = pBuf;
    check("23-character identifier", abcdefghijklmnopqrstuvw(4) == 5);
    check("falling off the end returns 0", fallsOff(0) == 0);
    check("else-if chain takes the middle branch", elseIfChain(1) == 2);
    check("pointer on the right of +", *(1 + p) == 'b');
    check("syscall accepts 7 arguments", syscall(4, 1, emitBuf, 0, 0, 0, 0) == 0);
    check("both char pointer forms (1)", bothForms1(pBuf, xBuf) == 'a' + '2');
    check("both char pointer forms (2)", bothForms2(pBuf, xBuf) == 'b' + '1');
}

int main() {
    testGlobals();
    testLiterals();
    testByteTypes();
    testArithmetic();
    testComparisons();
    testAssignment();
    testControlFlow();
    testFunctions();
    testArrays();
    testArrays2();
    testCalls();
    testLocals();
    testIncDec();
    testRecursion();
    testLiterals2();
    testLongJumps();
    testEmit();
    testSyscall();
    testSupportedForms();
    testRegisterLocals();
    testFileIO();
    testLocalAlias();
    testPointers();
    testConstants();
    testConstantShadowing();
    testProgramFlow();
    testBenchmark();
    print("\npassed: "); printNum(passes, 10);
    print(", failed: "); printNum(failures, 10);
    emit('\n');
    if (failures == 0) { print("all checks passed\n"); }
    else { printNum(failures, 10); print(" check(s) failed!\n"); }
    return failures != 0;
}
