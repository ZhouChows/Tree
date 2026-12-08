BITS 64
DEFAULT REL

; Minimal expression evaluator for Linux x86-64.

section .bss
    input       resb 4096
    input_len   resq 1
    pos         resq 1
    parse_error resb 1
    outbuf      resb 64

section .rodata
    error_msg   db "Error: invalid expression, overflow, or division by zero", 10
    error_len   equ $ - error_msg

section .text
global _start

_start:
    xor eax, eax
    xor edi, edi
    lea rsi, [input]
    mov edx, 4096
    syscall
    test rax, rax
    jle .error_exit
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

    call parse_expression
    mov r12, rax
    call skip_whitespace
    cmp byte [parse_error], 0
    jne .error_exit
    cmp rax, [input_len]
    je .print_result
    mov rax, [pos]
    cmp rax, [input_len]
    jne .error_exit
.print_result:
    mov rax, r12
    call print_integer
    mov eax, 60
    xor edi, edi
    syscall

.error_exit:
    mov eax, 1
    mov edi, 2
    lea rsi, [error_msg]
    mov edx, error_len
    syscall
    mov eax, 60
    mov edi, 1
    syscall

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

parse_expression:
    call parse_term
    push rax
.loop:
    cmp byte [parse_error], 0
    jne .failed
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .done
    movzx edx, byte [input + rcx]
    cmp dl, '+'
    je .operator
    cmp dl, '-'
    jne .done
.operator:
    inc rcx
    mov [pos], rcx
    push rdx
    call parse_term
    mov r8, rax
    pop rdx
    pop rax
    cmp byte [parse_error], 0
    jne .failed_no_stack
    cmp dl, '+'
    je .add
    sub rax, r8
    jo .overflow
    jmp .keep
.add:
    add rax, r8
    jo .overflow
.keep:
    push rax
    jmp .loop
.done:
    pop rax
    ret
.failed:
    pop rax
    xor eax, eax
    ret
.failed_no_stack:
    xor eax, eax
    ret
.overflow:
    mov byte [parse_error], 1
    xor eax, eax
    ret

parse_term:
    call parse_factor
    push rax
.loop:
    cmp byte [parse_error], 0
    jne .failed
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .done
    movzx edx, byte [input + rcx]
    cmp dl, '*'
    je .operator
    cmp dl, '/'
    jne .done
.operator:
    inc rcx
    mov [pos], rcx
    push rdx
    call parse_factor
    mov r8, rax
    pop rdx
    pop rax
    cmp byte [parse_error], 0
    jne .failed_no_stack
    cmp dl, '*'
    je .multiply
    test r8, r8
    jz .overflow
    cmp rax, 0x8000000000000000
    jne .divide
    cmp r8, -1
    je .overflow
.divide:
    cqo
    idiv r8
    jmp .keep
.multiply:
    imul rax, r8
    jo .overflow
.keep:
    push rax
    jmp .loop
.done:
    pop rax
    ret
.failed:
    pop rax
    xor eax, eax
    ret
.failed_no_stack:
    xor eax, eax
    ret
.overflow:
    mov byte [parse_error], 1
    xor eax, eax
    ret

parse_factor:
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
    cmp dl, '0'
    jb .invalid
    cmp dl, '9'
    ja .invalid

    xor eax, eax
.number_loop:
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .number_done
    movzx edx, byte [input + rcx]
    cmp dl, '0'
    jb .number_done
    cmp dl, '9'
    ja .number_done
    sub edx, '0'
    imul rax, rax, 10
    jo .invalid
    add rax, rdx
    jo .invalid
    inc rcx
    mov [pos], rcx
    jmp .number_loop
.number_done:
    ret
.unary_plus:
    inc rcx
    mov [pos], rcx
    jmp parse_factor
.unary_minus:
    inc rcx
    mov [pos], rcx
    call parse_factor
    neg rax
    jo .invalid
    ret
.parenthesized:
    inc rcx
    mov [pos], rcx
    call parse_expression
    cmp byte [parse_error], 0
    jne .invalid
    push rax
    call skip_whitespace
    mov rcx, [pos]
    cmp rcx, [input_len]
    jae .missing_close
    cmp byte [input + rcx], ')'
    jne .missing_close
    inc rcx
    mov [pos], rcx
    pop rax
    ret
.missing_close:
    pop rax
.invalid:
    mov byte [parse_error], 1
    xor eax, eax
    ret

print_integer:
    mov r9, rax
    test r9, r9
    jns .save_positive
    neg r9
.save_positive:
    lea rsi, [outbuf + 63]
    mov byte [rsi], 10
    mov r10, 1
    mov rbx, 10
.digits:
    mov rax, r9
    xor edx, edx
    div rbx
    mov r9, rax
    add dl, '0'
    dec rsi
    mov [rsi], dl
    inc r10
    test r9, r9
    jne .digits

    mov rax, [rsp]
    cmp rax, 0
    jl .save_negative
    jmp .write
.save_negative:
    dec rsi
    mov byte [rsi], '-'
    inc r10
.write:
    mov eax, 1
    mov edi, 1
    mov rdx, r10
    syscall
    ret
