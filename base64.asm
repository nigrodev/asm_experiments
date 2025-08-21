SECTION .data
	; random bytes used as an example here
	; relevant: https://xkcd.com/221/
    random_bytes db 0x9e, 0x65, 0x5b, 0x9c, 0xd0, 0x1e, 0x26, 0x9a, 0x1c, 0xf2, 0xeb, 0x81, 0x3b, 0x70, 0x11, 0x7e
    base64_table db "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

; ref: https://www.nasm.us/xdoc/2.11.06/html/nasmdoc3.html#section-3.2.2
; unitialized data
SECTION .bss
    output_buffer resb 25 ; Buffer with uninitialized data for our base64 output
	; 16 bytes → 24 base-64 chars + null terminator
	
SECTION .text
global  _start

; Register definitions
%define LOOP_I     rcx  ; 64-bits
%define BYTES_LEN  r8   ; 64-bits
%define OUTPUT_IDX r9   ; 64-bits
%define OCTET_A    r10d ; 32-bits
%define OCTET_B    r11d ; 32-bits
%define OCTET_C    r12d ; 32-bits
%define TEMP_REG   r13d ; 32-bits
%define TEMP_IDX   r14  ; 64-bits

_start:
    mov BYTES_LEN,  16         ; BYTES_LEN = 16
    xor LOOP_I,     LOOP_I     ; LOOP_I = 0
    xor OUTPUT_IDX, OUTPUT_IDX ; OUTPUT_IDX = 0

main_loop:
    ; Check if we've processed all input bytes
    cmp LOOP_I, BYTES_LEN
    jge done              ; Jump if LOOP_I >= BYTES_LEN
    
    ; Clear all needed octets
    xor OCTET_B, OCTET_B ; OCTET_B = 0
    xor OCTET_C, OCTET_C ; OCTET_C = 0
    
    ; Load first byte (guaranteed to exist)
    movzx OCTET_A, byte [random_bytes + LOOP_I] ; OCTET_A = random_bytes[i]
    shl   OCTET_A, 16                           ; OCTET_A = OCTET_A << 16
    inc   LOOP_I                                ; i++
    
    ; Load second byte if available
    cmp   LOOP_I,  BYTES_LEN
    jge   encode_group                          ; No second byte
    movzx OCTET_B, byte [random_bytes + LOOP_I] ; OCTET_B = random_bytes[i]
    shl   OCTET_B, 8                            ; OCTET_B = OCTET_B << 8
    inc   LOOP_I                                ; i++
    
    ; Load third byte if available  
    cmp   LOOP_I,  BYTES_LEN
    jge   encode_group                          ; No third byte
    movzx OCTET_C, byte [random_bytes + LOOP_I] ; OCTET_C = random_bytes[i]
	; There is no need to apply any left-shifting to OCTET_C
    inc   LOOP_I

encode_group:
	; OCTET_A = OCTET_A | OCTET_B | OCTET_C;
    or OCTET_A, OCTET_B
	or OCTET_A, OCTET_C

 	; First character
    mov TEMP_REG, OCTET_A
    shr TEMP_REG, 18      ; TEMP_REG >> 8
    and TEMP_REG, 0x3F    ; TEMP_REG && 0x3F
	
    mov al,                           [base64_table + TEMP_REG]
    mov [output_buffer + OUTPUT_IDX], al
    inc OUTPUT_IDX
    
    ; Second character
    mov TEMP_REG, OCTET_A
    shr TEMP_REG, 12      ; TEMP_REG >> 12
    and TEMP_REG, 0x3F    ; TEMP_REG && 0x3F
	
    mov al,                           [base64_table + TEMP_REG]
    mov [output_buffer + OUTPUT_IDX], al
    inc OUTPUT_IDX
    
    ; Third character
    ; Calculate how many input bytes we had
    mov TEMP_IDX, BYTES_LEN
	inc TEMP_IDX            ; TEMP_IDX = BYTES_LEN + 1
    
    cmp LOOP_I, TEMP_IDX
    ja  pad_char         ; Pad char if LOOP_I > (BYTES_LEN + 1)

	; Else..
    mov TEMP_REG, OCTET_A
    shr TEMP_REG, 6                         ; TEMP_REG >> 6
    and TEMP_REG, 0x3F                      ; TEMP_REG && 0x3F
    mov al,       [base64_table + TEMP_REG]
    jmp store_char
pad_char:
    mov al, '='
store_char:
    mov [output_buffer + OUTPUT_IDX], al
    inc OUTPUT_IDX
    
    ; Fourth character
	cmp LOOP_I, BYTES_LEN
	ja  pad_char2         ; Pad char if LOOP_I > BYTES_LEN

	; Else...
	mov TEMP_REG, OCTET_A
    and TEMP_REG, 0x3F    ; TEMP_REG && 0x3F
	
    mov al, [base64_table + TEMP_REG]
    jmp store_char2
pad_char2:
	mov al, '='
store_char2:
    mov [output_buffer + OUTPUT_IDX], al
    inc OUTPUT_IDX
    
    jmp main_loop

done:
    ; Add newline
    mov byte [output_buffer + OUTPUT_IDX], 10
    inc OUTPUT_IDX
    
    ; Write to stdout
    mov rax, 1             ; sys_write
    mov rdi, 1             ; stdout
    mov rsi, output_buffer ; buffer
    mov rdx, OUTPUT_IDX    ; length
    syscall
    
    ; Exit
    mov rax, 60 ; sys_exit
    mov rdi, 0  ; exit status
    syscall
