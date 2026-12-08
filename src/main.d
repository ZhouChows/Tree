BITS 64
DEFAULT REL

; D-Base expression evaluator, NASM x86-64, Linux.
; All language implementation source is kept in .d files.

%define INPUT_CAP 4096

section .bss
    input       resb INPUT_CAP
    input_len   resq 1
    pos         resq 1
    number_limit resq 1
    strict_number resb 1
    parse_error resb 1
    value_type  resb 1             ; 0 = number, 1 = string
    string_value resb INPUT_CAP
    string_len  resq 1

section .rodata
    ten         dq 10.0
    one         dq 1.0
    zero        dq 0.0
    digit_format db "%g", 10, 0
    error_msg   db "Error: invalid expression or non-numeric string used in arithmetic", 10
    error_len   equ $ - error_msg

section .text
global main
extern printf

main:
    push rbp
    mov rbp, rsp
    sub rsp, 16

    ; Read one expression from stdin.
    xor eax, eax
    xor edi, edi
    lea rsi, [input]
    mov edx, INPUT_CAP - 1
    syscall
    test rax, rax
    jle .error
    mov [input_len], rax

    xor rcx, rcx
.find_newline:
    cmp rcx, [input_len]
    jae .input_ready
    cmp byte [input + rcx], 10
    je .truncate_input
    inc rcx
    jmp .find_newline
.truncate_input:
    mov [input_len], rcx
.input_ready:
    mov qword [pos], 0
    mov byte [parse_error], 0
    mov byte [value_type], 0

    call parse_expression
    movsd [rbp - 8], xmm0
    call skip_whitespace
    cmp byte [parse_error], 0
    jne .error
    mov rax, [pos]
    cmp rax, [input_len]
    jne .error

    cmp byte [value_type], 1
    je .print_string
    lea rdi, [digit_format]
    movsd xmm0, [rbp - 8]
    mov eax, 1                    ; one SSE variadic argument
    call printf wrt ..plt
    xor eax, eax
    leave
    ret

.print_string:
    mov eax, 1                    ; sys_write
    mov edi, 1
    lea rsi, [string_value]
    mov rdx, [string_len]
    syscall
    mov eax, 1
    mov edi, 1
    lea rsi, [newline]
    mov edx, 1
    syscall
    xor eax, eax
    leave
    ret

.error:
    mov eax, 1                    ; sys_write
    mov edi, 2
    lea rsi, [error_msg]
    mov edx, error_len
    syscall
    mov eax, 1
    leave
    ret

skip_whitespace:
.loop:
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .done
    movzx eax, byte [input + rcx]
    cmp al, ' '
    je .advance
    cmp al, 9
    je .advance
    cmp al, 13
    je .advance
    cmp al, 10
    je .advance
    jmp .done
.advance:
    inc rcx
    mov [pos], rcx
    jmp .loop
.done:
    ret

; expression := term (('+' | '-') term)*
parse_expression:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    call parse_term
    movsd [rbp - 8], xmm0
    movzx eax, byte [value_type]
    mov [rbp - 16], rax
.loop:
    cmp byte [parse_error], 0
    jne .done
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .done
    mov al, [input + rcx]
    cmp al, '+'
    je .operator
    cmp al, '-'
    jne .done
.operator:
    mov [rbp - 24], al
    inc rcx
    mov [pos], rcx
    call parse_term
    cmp byte [parse_error], 0
    jne .done
    cmp qword [rbp - 16], 0
    jne .invalid_type
    cmp byte [value_type], 0
    jne .invalid_type
    movsd xmm1, [rbp - 8]
    cmp byte [rbp - 24], '+'
    je .add
    subsd xmm1, xmm0
    jmp .save
.add:
    addsd xmm1, xmm0
.save:
    movsd [rbp - 8], xmm1
    mov byte [value_type], 0
    jmp .loop
.done:
    movsd xmm0, [rbp - 8]
    leave
    ret
.invalid_type:
    mov byte [parse_error], 1
    jmp .done

; term := factor (('*' | '/') factor)*
parse_term:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    call parse_factor
    movsd [rbp - 8], xmm0
    movzx eax, byte [value_type]
    mov [rbp - 16], rax
.loop:
    cmp byte [parse_error], 0
    jne .done
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .done
    mov al, [input + rcx]
    cmp al, '*'
    je .operator
    cmp al, '/'
    jne .done
.operator:
    mov [rbp - 24], al
    inc rcx
    mov [pos], rcx
    call parse_factor
    cmp byte [parse_error], 0
    jne .done
    cmp qword [rbp - 16], 0
    jne .invalid_type
    cmp byte [value_type], 0
    jne .invalid_type
    movsd xmm1, [rbp - 8]
    cmp byte [rbp - 24], '*'
    je .multiply
    ucomisd xmm0, [zero]
    je .invalid_type
    divsd xmm1, xmm0
    jmp .save
.multiply:
    mulsd xmm1, xmm0
.save:
    movsd [rbp - 8], xmm1
    mov byte [value_type], 0
    jmp .loop
.done:
    movsd xmm0, [rbp - 8]
    leave
    ret
.invalid_type:
    mov byte [parse_error], 1
    jmp .done

; factor := number | quoted-string | '(' expression ')' | unary +/- factor
parse_factor:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .invalid
    movzx edx, byte [input + rcx]
    cmp dl, '+'
    je .unary_plus
    cmp dl, '-'
    je .unary_minus
    cmp dl, '('
    je .parenthesized
    cmp dl, '"'
    je .quoted
    cmp dl, "'"
    je .quoted
    cmp dl, '`'
    je .quoted
    cmp dl, '0'
    jb .invalid
    cmp dl, '9'
    jbe .number
    cmp dl, '.'
    je .number
    jmp .invalid

.number:
    mov byte [strict_number], 0
    mov qword [number_limit], INPUT_CAP
    call parse_decimal
    leave
    ret

.unary_plus:
    inc rcx
    mov [pos], rcx
    call parse_factor
    leave
    ret
.unary_minus:
    inc rcx
    mov [pos], rcx
    call parse_factor
    cmp byte [value_type], 0
    jne .invalid
    xorpd xmm1, xmm1
    subsd xmm1, xmm0
    movapd xmm0, xmm1
    leave
    ret

.parenthesized:
    inc rcx
    mov [pos], rcx
    call parse_expression
    cmp byte [parse_error], 0
    jne .done
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .invalid
    cmp byte [input + rcx], ')'
    jne .invalid
    inc rcx
    mov [pos], rcx
.done:
    leave
    ret

.quoted:
    mov [rbp - 1], dl            ; quote character
    lea rax, [rcx + 1]
    mov [rbp - 16], rax          ; string content start
    inc rcx
.find_quote:
    cmp rcx, [input_len]
    jae .invalid
    mov al, [input + rcx]
    cmp al, '\\'
    je .skip_escaped
    cmp al, [rbp - 1]
    je .quote_found
    inc rcx
    jmp .find_quote
.skip_escaped:
    add rcx, 2
    jmp .find_quote
.quote_found:
    mov [rbp - 24], rcx          ; closing quote offset
    mov [number_limit], rcx
    mov rax, [rbp - 16]
    mov [pos], rax
    mov byte [strict_number], 1
    mov byte [parse_error], 0
    call parse_decimal
    cmp byte [parse_error], 0
    jne .as_string
    mov rax, [pos]
    cmp rax, [number_limit]
    jne .as_string
    mov rax, [rbp - 24]
    inc rax
    mov [pos], rax
    mov byte [value_type], 0
    leave
    ret
.as_string:
    ; Non-numeric quoted contents remain a string value. Backslash escapes
    ; are preserved literally in this first implementation.
    mov byte [parse_error], 0
    mov byte [value_type], 1
    mov rsi, [rbp - 16]
    mov rcx, [rbp - 24]
    sub rcx, rsi
    mov [string_len], rcx
    lea rdi, [string_value]
    mov rdx, rcx
    rep movsb
    mov rax, [rbp - 24]
    inc rax
    mov [pos], rax
    xorpd xmm0, xmm0
    leave
    ret
.invalid:
    mov byte [parse_error], 1
    xorpd xmm0, xmm0
    leave
    ret

; Parse a decimal number at pos. For quoted strings, strict_number requires
; every character up to number_limit to belong to the numeric spelling.
; Accepted syntax: [+-]? (digits ('.' digits*)? | '.' digits+).
parse_decimal:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    mov qword [rbp - 8], 0       ; digit count
    mov byte [rbp - 9], 0        ; decimal point seen
    movsd xmm0, [zero]
    movsd xmm2, [one]            ; fractional scale

    mov rcx, [pos]
    cmp rcx, [number_limit]
    jae .no_digits
    mov al, [input + rcx]
    cmp al, '-'
    jne .check_plus
    mov byte [rbp - 10], 1
    inc rcx
    jmp .scan
.check_plus:
    mov byte [rbp - 10], 0
    cmp al, '+'
    jne .scan
    inc rcx
.scan:
    cmp rcx, [number_limit]
    jae .finished
    movzx edx, byte [input + rcx]
    cmp dl, '0'
    jb .not_digit
    cmp dl, '9'
    ja .not_digit
    sub edx, '0'
    inc qword [rbp - 8]
    cmp byte [rbp - 9], 0
    jne .fraction_digit
    mulsd xmm0, [ten]
    cvtsi2sd xmm1, rdx
    addsd xmm0, xmm1
    inc rcx
    jmp .scan
.fraction_digit:
    cvtsi2sd xmm1, rdx
    mulsd xmm1, xmm2
    addsd xmm0, xmm1
    divsd xmm2, [ten]
    inc rcx
    jmp .scan
.not_digit:
    cmp dl, '.'
    jne .finished
    cmp byte [rbp - 9], 0
    jne .bad
    mov byte [rbp - 9], 1
    inc rcx
    jmp .scan
.finished:
    cmp qword [rbp - 8], 0
    je .no_digits
    cmp byte [strict_number], 0
    je .apply_sign
    cmp rcx, [number_limit]
    jne .bad
.apply_sign:
    cmp byte [rbp - 10], 0
    je .success
    xorpd xmm1, xmm1
    subsd xmm1, xmm0
    movapd xmm0, xmm1
.success:
    mov [pos], rcx
    mov byte [value_type], 0
    leave
    ret
.no_digits:
.bad:
    mov byte [parse_error], 1
    xorpd xmm0, xmm0
    leave
    ret

section .data
newline db 10
