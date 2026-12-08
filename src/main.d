BITS 64
DEFAULT REL

; D-Base node-runtime prototype (NASM, Linux x86-64, System V ABI).
; This initial version implements the node data model and tree operations.
; It is a runtime foundation, not yet a source-language parser/evaluator.

%define NODE_SIZE       96
%define N_PARENT        0
%define N_FIRST_CHILD   8
%define N_NEXT_SIBLING 16
%define N_NAME         24
%define N_NAME_LEN     32
%define N_TYPE         40
%define N_VALUE        48
%define N_VALUE_LEN    56
%define N_RVA          64
%define N_BODY         72
%define N_BODY_LEN     80
%define N_PARAMS       88

%define TYPE_NODE      0
%define TYPE_NUMBER    1
%define TYPE_STRING    2
%define TYPE_FUNCTION  3

section .rodata
    demo_format db "D-Base node runtime prototype", 10
                db "root.name=%s", 10
                db "child.name=%s", 10
                db "function.name=%s", 10
                db "function.body=%.*s", 10
                db "parameter.name=%s", 10, 0
    demo_ok     db "tree lookup: OK", 10, 0
    root_name   db "example.d"
    root_name_len equ $ - root_name
    child_name  db "math"
    child_name_len equ $ - child_name
    fn_name     db "sum"
    fn_name_len equ $ - fn_name
    param_name  db "a"
    param_name_len equ $ - param_name
    body_text   db "return a + b;"
    body_text_len equ $ - body_text

section .data
    root_anchor db 0              ; example compiled-node anchor for RVA demo

section .bss
    root_node   resq 1
    child_node  resq 1
    fn_node     resq 1
    param_node  resq 1

section .text
global main
extern calloc
extern printf
extern memcmp
extern __executable_start

main:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8                    ; align stack before calls

    ; Build example.d.math.sum and a parameter child named a.
    lea rdi, [root_name]
    mov esi, root_name_len
    mov edx, TYPE_NODE
    call node_new
    test rax, rax
    jz .fail
    mov [root_node], rax
    mov rdi, rax
    lea rsi, [rel root_anchor]
    call node_set_rva

    lea rdi, [child_name]
    mov esi, child_name_len
    mov edx, TYPE_NODE
    call node_new
    test rax, rax
    jz .fail
    mov [child_node], rax
    mov rdi, [root_node]
    mov rsi, rax
    call node_add_child

    lea rdi, [fn_name]
    mov esi, fn_name_len
    mov edx, TYPE_FUNCTION
    call node_new
    test rax, rax
    jz .fail
    mov [fn_node], rax
    lea rsi, [body_text]
    mov edx, body_text_len
    xor ecx, ecx
    mov rdi, rax
    call node_set_function
    mov rdi, [child_node]
    mov rsi, [fn_node]
    call node_add_child

    lea rdi, [param_name]
    mov esi, param_name_len
    mov edx, TYPE_NODE
    call node_new
    test rax, rax
    jz .fail
    mov [param_node], rax
    mov rdi, [fn_node]
    mov rsi, rax
    call node_add_child

    ; Exercise dotted lookup: root.math.sum.a
    mov rdi, [root_node]
    lea rsi, [child_name]
    mov edx, child_name_len
    call node_find_child
    test rax, rax
    jz .fail
    mov rdi, rax
    lea rsi, [fn_name]
    mov edx, fn_name_len
    call node_find_child
    test rax, rax
    jz .fail
    mov rdi, rax
    lea rsi, [param_name]
    mov edx, param_name_len
    call node_find_child
    test rax, rax
    jz .fail
    cmp rax, [param_node]
    jne .fail

    ; Display the example tree and function metadata.
    lea rdi, [demo_format]
    mov rsi, [root_node]
    call node_name
    mov rsi, rax
    mov rdi, [child_node]
    call node_name
    mov rdx, rax
    mov rdi, [fn_node]
    call node_name
    mov rcx, rax
    mov rdi, [fn_node]
    call node_body
    mov r8, rdx                   ; body length returned in RDX
    mov r9, rax                   ; body pointer
    mov rdi, [param_node]
    call node_name
    ; printf varargs: format, root, child, function, body_len, body, param
    ; Preserve printf arguments in stack locals to avoid caller-clobbered regs.
    sub rsp, 64
    mov [rsp], rsi
    mov [rsp + 8], rdx
    mov [rsp + 16], rcx
    mov [rsp + 24], r8
    mov [rsp + 32], r9
    mov [rsp + 40], rax
    lea rdi, [demo_format]
    mov rsi, [rsp]
    mov rdx, [rsp + 8]
    mov rcx, [rsp + 16]
    mov r8, [rsp + 24]
    mov r9, [rsp + 32]
    mov rax, [rsp + 40]
    mov [rsp + 48], rax          ; 7th arg on stack
    xor eax, eax
    call printf wrt ..plt
    add rsp, 64

    lea rdi, [demo_ok]
    xor eax, eax
    call printf wrt ..plt
    xor eax, eax
    jmp .return
.fail:
    mov eax, 1
.return:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

; node_new(name, name_len, type) -> Node*. Name storage is borrowed and must
; remain valid for the lifetime of the node (normally source/image storage).
node_new:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], rdi
    mov [rbp - 16], rsi
    mov [rbp - 24], rdx
    mov edi, 1
    mov esi, NODE_SIZE
    call calloc wrt ..plt
    test rax, rax
    jz .done
    mov rcx, [rbp - 8]
    mov [rax + N_NAME], rcx
    mov rcx, [rbp - 16]
    mov [rax + N_NAME_LEN], rcx
    mov rcx, [rbp - 24]
    mov [rax + N_TYPE], cl
.done:
    leave
    ret

; node_add_child(parent, child) appends child and sets its parent.
node_add_child:
    test rdi, rdi
    jz .done
    test rsi, rsi
    jz .done
    mov [rsi + N_PARENT], rdi
    mov qword [rsi + N_NEXT_SIBLING], 0
    mov rax, [rdi + N_FIRST_CHILD]
    test rax, rax
    jz .first
.loop:
    mov rdx, [rax + N_NEXT_SIBLING]
    test rdx, rdx
    jz .append
    mov rax, rdx
    jmp .loop
.append:
    mov [rax + N_NEXT_SIBLING], rsi
    ret
.first:
    mov [rdi + N_FIRST_CHILD], rsi
.done:
    ret

; node_find_child(parent, name, name_len) -> child or NULL.
node_find_child:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    test rbx, rbx
    jz .not_found
    mov rbx, [rbx + N_FIRST_CHILD]
.loop:
    test rbx, rbx
    jz .not_found
    cmp [rbx + N_NAME_LEN], r13
    jne .next
    mov rdi, [rbx + N_NAME]
    mov rsi, r12
    mov rdx, r13
    call memcmp wrt ..plt
    test eax, eax
    jz .found
.next:
    mov rbx, [rbx + N_NEXT_SIBLING]
    jmp .loop
.found:
    mov rax, rbx
    jmp .done
.not_found:
    xor eax, eax
.done:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

; node_name(node) -> NUL-terminated name pointer, or empty string.
node_name:
    test rdi, rdi
    jz .empty
    mov rax, [rdi + N_NAME]
    ret
.empty:
    lea rax, [empty_string]
    ret

; node_set_value(node, bytes, length, type). Data pointer is borrowed.
node_set_value:
    test rdi, rdi
    jz .done
    mov [rdi + N_VALUE], rsi
    mov [rdi + N_VALUE_LEN], rdx
    mov [rdi + N_TYPE], cl
.done:
    ret

; node_value(node) -> pointer; RDX = byte length.
node_value:
    test rdi, rdi
    jz .empty
    mov rdx, [rdi + N_VALUE_LEN]
    mov rax, [rdi + N_VALUE]
    ret
.empty:
    xor eax, eax
    xor edx, edx
    ret

; node_set_rva(node, image_label): store address relative to ELF image base.
node_set_rva:
    test rdi, rdi
    jz .done
    lea rax, [rel __executable_start]
    sub rsi, rax
    mov [rdi + N_RVA], rsi
.done:
    ret

; node_address(node) -> relative virtual address, zero for NULL.
node_address:
    test rdi, rdi
    jz .empty
    mov rax, [rdi + N_RVA]
    ret
.empty:
    xor eax, eax
    ret

; node_set_function(node, body_ptr, body_len, parameter_entity)
node_set_function:
    test rdi, rdi
    jz .done
    mov [rdi + N_BODY], rsi
    mov [rdi + N_BODY_LEN], rdx
    mov [rdi + N_PARAMS], rcx
.done:
    ret

; node_body(node) -> body pointer; RDX = body length.
node_body:
    test rdi, rdi
    jz .empty
    mov rdx, [rdi + N_BODY_LEN]
    mov rax, [rdi + N_BODY]
    ret
.empty:
    xor eax, eax
    xor edx, edx
    ret

section .rodata
empty_string db 0
