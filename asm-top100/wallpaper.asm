; PoetryMini ASM - 100 poems LZMS-embedded, zero CRT, BMP output
BITS 64
DEFAULT REL

extern ExitProcess, FreeLibrary, ReadFile, WriteFile, GetTickCount, GetEnvironmentVariableW, CreateDirectoryW
extern CreateFileW, CloseHandle, GetCommandLineW, GetLocalTime, LoadLibraryW, GetProcAddress
extern SystemParametersInfoW
extern CreateCompatibleDC, CreateDIBSection, SelectObject, DeleteDC, DeleteObject
extern CreateFontW, SetTextColor, SetBkMode, TextOutW, GdiFlush, CreatePen, Polyline
extern RegSetKeyValueW

%define W 1920
%define H 1080
%define STRIDE 5760
%define BS 40
%define STRIP_BYTES 230400
%define COMP_SIZE 7992

%macro API 1
    sub rsp, 160
    call %1
    add rsp, 160
%endmacro

section .bss
    align 16
    L_RIDGE:   resb 8192
    L_RIDGE2:  resb 8192
    L_RAW:     resb 16384
    L_LOC:     resb 1024
    L_DIR:     resb 1024
    L_OUT:     resb 2048
    L_TMP_AREA: resb 1024
    g_flags:   resq 1
    g_outarg:  resq 1
    g_seed:    resq 1
    g_dhandle: resq 1
    g_hdc:     resq 1
    g_bits:    resq 1
    g_hbm:     resq 1
    g_outsize: resq 1
    g_lastidx: resd 1
    g_htmp:    resq 4
    g_cabmod:  resq 1
    g_hfile:   resq 1
    g_band:    resq 1
    g_y0:      resq 1

section .text
global start

; find_wstr(rsi=haystack, rdi=needle) -> rax=ptr or 0
find_wstr:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp-8], rsi
.outer:
    mov rax, [rbp-8]
    cmp word [rax], 0
    je .nf
    mov [rbp-16], rax
    mov [rbp-24], rdi
.inner:
    mov rax, [rbp-24]
    movzx edx, word [rax]
    test edx, edx
    jz .found
    mov rcx, [rbp-16]
    cmp dx, [rcx]
    jne .next
    add qword [rbp-24], 2
    add qword [rbp-16], 2
    jmp .inner
.next:
    add qword [rbp-8], 2
    jmp .outer
.found:
    mov rax, [rbp-8]
    leave
    ret
.nf:
    xor eax, eax
    leave
    ret

; calc_sin(xmm0) -> xmm0
calc_sin:
    movq rax, xmm0
    mov [rsp-16], rax
    fld qword [rsp-16]
    fsin
    fstp qword [rsp-16]
    mov rax, [rsp-16]
    movq xmm0, rax
    ret

; mkfont(ecx=size) -> rax=HFONT
mkfont:
    push rbp
    mov rbp, rsp
    sub rsp, 192
    neg ecx
    mov dword [rsp+32], 400
    mov dword [rsp+40], 0
    mov dword [rsp+48], 0
    mov dword [rsp+56], 0
    mov dword [rsp+64], 134
    mov dword [rsp+72], 0
    mov dword [rsp+80], 0
    mov dword [rsp+88], 4
    mov dword [rsp+96], 0
    lea rax, [rel s_kaiti]
    mov [rsp+104], rax
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    call CreateFontW
    leave
    ret

; vcol(rcx=hdc, rdx=hfont, r8d=xc, r9d=yt, r10d=pitch, rsi=wstr)
vcol:
    push rbp
    mov rbp, rsp
    sub rsp, 128
    mov [rbp-8], rcx
    mov [rbp-16], rdx
    mov [rbp-24], r8d
    mov [rbp-32], r9d
    mov [rbp-40], r10d
    mov [rbp-48], rsi
    ; SelectObject(hdc, hfont)
    sub rsp, 160
    mov rcx, [rbp-8]
    mov rdx, [rbp-16]
    call SelectObject
    add rsp, 160
.vc_loop:
    mov rax, [rbp-48]
    cmp word [rax], 0
    je .vc_done
    sub rsp, 160
    mov rcx, [rbp-8]
    mov edx, [rbp-24]
    sub edx, 20
    mov r8d, [rbp-32]
    mov r9, [rbp-48]
    mov dword [rsp+32], 1
    call TextOutW
    add rsp, 160
    add qword [rbp-48], 2
    mov eax, [rbp-40]
    add [rbp-32], eax
    jmp .vc_loop
.vc_done:
    sub rsp, 160
    call GdiFlush
    add rsp, 160
    leave
    ret

draw_strip:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 512
    ; ---- 1. Paper texture (bottom-up: logical y=0 is at row 1079 in memory) ----
    mov r15, [rel g_bits]
    mov eax, BS-1
    imul eax, STRIDE
    add r15, rax
    xor r8, r8
    mov r9d, 0x12345678
    mov eax, dword [rel g_band]
    imul eax, 987654321
    add r9d, eax
    .py:
        cmp r8, BS
        jae .p_done
        mov rax, r8
        add rax, [rel g_y0]
        sub rax, 470
        imul rax, rax
        shr rax, 21
        mov r10, rax
        mov r11, r15
        xor ecx, ecx
        .px:
            cmp rcx, W
            jae .p_next
            imul r9d, r9d, 1664525
            add r9d, 1013904223
            mov ebx, r9d
            shr ebx, 25
            sub ebx, 32
            sar ebx, 2
            sub ebx, r10d
            lea edx, [ebx + 231]
            call clamp_reg
            mov [r11], al
            lea edx, [ebx + 239]
            call clamp_reg
            mov [r11+1], al
            lea edx, [ebx + 245]
            call clamp_reg
            mov [r11+2], al
            add r11, 3
            inc rcx
            jmp .px
        .p_next:
            sub r15, STRIDE
            inc r8
            jmp .py
    .p_done:
    API GdiFlush
    API GdiFlush

    ; ---- 2. Four ink mountain layers ----
    ; rbx = ridge x, r14 = layer idx, r15 = y loop / ptr
    xor r14, r14
    .mtn_l:
        cmp r14, 4
        jae .mtn_done
        xor rbx, rbx             ; x
        .rx:
            cmp rbx, W
            jae .r_smooth
            cvtsi2sd xmm7, rbx
            ; wave1
            movsd xmm0, xmm7
            lea rcx, [rel mtn_f1]
            mulsd xmm0, [rcx + r14*8]
            lea rcx, [rel mtn_p1]
            addsd xmm0, [rcx + r14*8]
            call calc_sin
            movsd xmm6, xmm0
            lea rcx, [rel mtn_a1]
            mulsd xmm6, [rcx + r14*8]
            ; wave2
            movsd xmm0, xmm7
            lea rcx, [rel mtn_f2]
            mulsd xmm0, [rcx + r14*8]
            lea rcx, [rel mtn_p2]
            addsd xmm0, [rcx + r14*8]
            call calc_sin
            lea rcx, [rel mtn_a2]
            mulsd xmm0, [rcx + r14*8]
            addsd xmm6, xmm0
            cvtsd2si eax, xmm6
            lea rcx, [rel mtn_base]
            mov edx, [rcx + r14*4]
            sub edx, eax
            lea rcx, [rel L_RIDGE]
            mov [rcx + rbx*4], edx
            inc rbx
            jmp .rx
        .r_smooth:
            ; copy to RIDGE2 and do 2 binomial passes
            lea rsi, [rel L_RIDGE]
            lea rdi, [rel L_RIDGE2]
            mov ecx, W
            rep movsd
            mov r8d, 6
            .sm_p:
                lea rsi, [rel L_RIDGE2]
                mov rbx, 2
                .sm_i:
                    cmp rbx, W-2
                    jae .sm_nx
                    mov eax, [rsi + (rbx-2)*4]
                    add eax, [rsi + (rbx-1)*4]
                    add eax, [rsi + rbx*4]
                    add eax, [rsi + (rbx+1)*4]
                    add eax, [rsi + (rbx+2)*4]
                    cdq
                    mov ecx, 5
                    idiv ecx
                    lea rdx, [rel L_RIDGE]
                    mov [rdx + rbx*4], eax
                    inc rbx
                    jmp .sm_i
                .sm_nx:
                    lea rsi, [rel L_RIDGE]
                    lea rdi, [rel L_RIDGE2]
                    mov ecx, W
                    rep movsd
                    dec r8d
                    jnz .sm_p

        ; paint wash clipped to strip
        xor ebx, ebx
        .wx:
            cmp ebx, W
            jae .wx_done
            lea rcx, [rel L_RIDGE]
            mov r8d, [rcx + rbx*4]
            lea rcx, [rel mtn_fade]
            mov r9d, [rcx + r14*4]
            mov eax, r8d
            sub eax, dword [rel g_y0]
            cmp eax, 0
            jge .gs_ok
            xor eax, eax
            .gs_ok:
            mov [rel L_TMP_AREA+900], eax
            mov ecx, r8d
            sub ecx, dword [rel g_y0]
            add ecx, r9d
            cmp ecx, BS
            jle .ge_ok
            mov ecx, BS
            .ge_ok:
            mov [rel L_TMP_AREA+904], ecx
            mov r11d, eax
            .wy:
                cmp r11d, [rel L_TMP_AREA+904]
                jae .wx_next
                mov eax, r11d
                add eax, dword [rel g_y0]
                sub eax, r8d
                mov ecx, r9d
                sub ecx, eax
                js .wx_next
                imul ecx, ecx
                lea rdx, [rel mtn_alpha]
                mov edx, [rdx + r14*4]
                imul ecx, edx
                mov eax, ecx
                cdq
                idiv r9d
                cdq
                idiv r9d
                cmp ebx, 1300
                jle .a_rdy
                mov ecx, 1920
                sub ecx, ebx
                imul eax, ecx
                cdq
                mov ecx, 620
                idiv ecx
            .a_rdy:
                mov [rel L_TMP_AREA+908], eax
                mov eax, BS-1
                sub eax, r11d
                imul eax, STRIDE
                movsxd rax, eax
                mov r15, [rel g_bits]
                add r15, rax
                lea eax, [ebx + ebx*2]
                cdqe
                add r15, rax
                movzx eax, byte [r15]
                lea rdx, [rel mtn_inkB]
                movzx ecx, byte [rdx + r14]
                sub ecx, eax
                imul ecx, [rel L_TMP_AREA+908]
                sar ecx, 8
                add eax, ecx
                mov [r15], al
                movzx eax, byte [r15+1]
                lea rdx, [rel mtn_inkG]
                movzx ecx, byte [rdx + r14]
                sub ecx, eax
                imul ecx, [rel L_TMP_AREA+908]
                sar ecx, 8
                add eax, ecx
                mov [r15+1], al
                movzx eax, byte [r15+2]
                lea rdx, [rel mtn_inkR]
                movzx ecx, byte [rdx + r14]
                sub ecx, eax
                imul ecx, [rel L_TMP_AREA+908]
                sar ecx, 8
                add eax, ecx
                mov [r15+2], al
                inc r11d
                jmp .wy
            .wx_next:
                inc ebx
                jmp .wx
        .wx_done:
            inc r14
            jmp .mtn_l
    .mtn_done:
    API GdiFlush
    API GdiFlush

    ; ---- 3. Birds (drawn once in full inside single band Y0=200) ----
    mov rax, [rel g_y0]
    cmp rax, 200
    jne .skip_birds
    lea rsi, [rel bird_pts]
    lea rdi, [rsp + 32]
    mov ecx, 24
    rep movsd
    lea rbx, [rsp + 32]
    mov ecx, 24
    .bo:
        mov eax, dword [rel g_y0]
        sub [rbx+4], eax
        add rbx, 8
        dec ecx
        jnz .bo
    sub rsp, 160
    xor ecx, ecx
    mov edx, 2
    mov r8d, 0x4A4642
    call CreatePen
    add rsp, 160
    mov r15, rax
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov rdx, r15
    call SelectObject
    add rsp, 160
    lea rbx, [rsp + 32]
    xor r14, r14
    .bl:
        cmp r14, 4
        jae .bld
        sub rsp, 160
        mov rcx, [rel g_hdc]
        mov rdx, rbx
        mov rax, r14
        imul rax, 24
        add rdx, rax
        mov r8d, 3
        call Polyline
        add rsp, 160
        inc r14
        jmp .bl
    .bld:
    API GdiFlush
    .skip_birds:
    ; ---- 4. Text & Seal ----
    mov rax, [rel g_y0]
    cmp rax, 700
    jge .after_art
    cmp rax, 80
    jle .after_art
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 1
    call SetBkMode
    add rsp, 160

    ; preloaded font     ; ft
    ; preloaded font     ; fb
    ; preloaded font    ; fa
    ; preloaded font    ; fs

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 1
    call SetBkMode
    add rsp, 160

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 0x191A1C
    call SetTextColor
    add rsp, 160
    movzx eax, word [r13]
    lea rsi, [r12 + 1600 + rax*2]
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov rdx, [rel L_TMP_AREA+0]
    mov r8d, 1732
    mov r9d, 150
    sub r9d, dword [rel g_y0]
    mov r10d, 62
    call vcol
    add rsp, 160

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 0x1A1C1E
    call SetTextColor
    add rsp, 160
    xor r14, r14
    mov qword [rel L_TMP_AREA+48], 1638
    .body_lp:
        cmp r14, 6
        jae .body_done
        movzx eax, word [r13 + 4 + r14*2]
        cmp eax, 0xFFFF
        je .body_done
        lea rsi, [r12 + 1600 + rax*2]
        sub rsp, 160
        mov rcx, [rel g_hdc]
        mov rdx, [rel L_TMP_AREA+8]
        mov r8, [rel L_TMP_AREA+48]
        mov r8d, r8d
        mov r9d, 220
        sub r9d, dword [rel g_y0]
        mov r10d, 63
        call vcol
        add rsp, 160
        sub qword [rel L_TMP_AREA+48], 76
        inc r14
        jmp .body_lp
    .body_done:
    mov rax, [rel L_TMP_AREA+48]
    add rax, 2
    mov [rel L_TMP_AREA+56], rax   ; xa

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 0x40464B
    call SetTextColor
    add rsp, 160
    movzx eax, word [r13 + 2]
    lea rsi, [r12 + 1600 + rax*2]
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov rdx, [rel L_TMP_AREA+16]
    mov r8, [rel L_TMP_AREA+56]
    mov r8d, r8d
    mov r9d, 296
    sub r9d, dword [rel g_y0]
    mov r10d, 40
    call vcol
    add rsp, 160

    movzx eax, word [r13 + 2]
    lea rsi, [r12 + 1600 + rax*2]
    xor ebx, ebx
    .wcnt:
        cmp word [rsi + rbx*2], 0
        je .wcnt_done
        inc ebx
        jmp .wcnt
    .wcnt_done:
    imul ecx, ebx, 22
    add ecx, 14
    mov [rel L_TMP_AREA+64], ecx   ; sh
    mov rax, [rel L_TMP_AREA+56]
    sub eax, 16
    mov [rel L_TMP_AREA+68], eax   ; sx
    imul edx, ebx, 40
    add edx, 314
    mov [rel L_TMP_AREA+72], edx   ; sy

    xor r10d, r10d
    .sl_y:
        cmp r10d, [rel L_TMP_AREA+64]
        jae .sl_done
        mov eax, [rel L_TMP_AREA+72]
        add eax, r10d
        sub eax, dword [rel g_y0]
        cmp eax, 0
        jl .sl_ny
        cmp eax, BS
        jge .sl_done
        mov [rel L_TMP_AREA+912], eax
        xor r11d, r11d
        .sl_x:
            cmp r11d, 32
            jae .sl_ny
            mov ecx, BS-1
            sub ecx, dword [rel L_TMP_AREA+912]
            imul ecx, STRIDE
            movsxd rcx, ecx
            mov r15, [rel g_bits]
            add r15, rcx
            mov ecx, [rel L_TMP_AREA+68]
            add ecx, r11d
            lea edx, [ecx + ecx*2]
            add r15, rdx
            cmp r11d, 0
            je .edge_c
            cmp r11d, 31
            je .edge_c
            mov byte [r15], 40
            mov byte [r15+1], 52
            mov byte [r15+2], 178
            jmp .nx_px
            .edge_c:
                mov byte [r15], 34
                mov byte [r15+1], 44
                mov byte [r15+2], 160
            .nx_px:
                inc r11d
                jmp .sl_x
        .sl_ny:
            inc r10d
            jmp .sl_y
    .sl_done:
    API GdiFlush

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 0xDEEFF6
    call SetTextColor
    add rsp, 160
    movzx eax, word [r13 + 2]
    lea rsi, [r12 + 1600 + rax*2]
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov rdx, [rel L_TMP_AREA+24]
    mov r8d, [rel L_TMP_AREA+68]
    add r8d, 26
    mov r9d, [rel L_TMP_AREA+72]
    add r9d, 8
    sub r9d, dword [rel g_y0]
    mov r10d, 22
    call vcol
    add rsp, 160


    .after_art:
    leave
    ret

start:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 4096

    mov qword [rel g_flags], 0
    mov qword [rel g_outarg], 0
    mov qword [rel g_seed], 0

    ; ---- --no-apply ----
    API GetCommandLineW
    mov rsi, rax
    lea rdi, [rel s_noapply]
    call find_wstr
    test rax, rax
    jz .no_seed
    mov qword [rel g_flags], 1
    .no_seed:

    ; ---- --seed ----
    API GetCommandLineW
    mov rsi, rax
    lea rdi, [rel s_seed]
    call find_wstr
    test rax, rax
    jz .out_check
    lea rsi, [rax+12]
    .s_sp:
        cmp word [rsi], ' '
        jne .s_eq
        add rsi, 2
        jmp .s_sp
    .s_eq:
        cmp word [rsi], '='
        jne .s_num
        add rsi, 2
        jmp .s_sp
    .s_num:
        xor r8, r8
        xor r9, r9
        cmp word [rsi], '-'
        jne .s_lp
        mov r9, 1
        add rsi, 2
    .s_lp:
        movzx eax, word [rsi]
        cmp eax, '0'
        jb .s_end
        cmp eax, '9'
        ja .s_end
        imul r8, r8, 10
        sub eax, '0'
        add r8, rax
        add rsi, 2
        jmp .s_lp
    .s_end:
        test r9, r9
        jz .s_sv
        neg r8
    .s_sv:
        mov [rel g_seed], r8
        or qword [rel g_flags], 2

    .out_check:
    API GetCommandLineW
    mov rsi, rax
    lea rdi, [rel s_out]
    call find_wstr
    test rax, rax
    jz .after_args
    lea rsi, [rax+10]
    .o_sp:
        cmp word [rsi], ' '
        jne .o_eq
        add rsi, 2
        jmp .o_sp
    .o_eq:
        cmp word [rsi], '='
        jne .o_val
        add rsi, 2
        jmp .o_sp
    .o_val:
        lea rdi, [rel L_OUT]
        xor ecx, ecx
        cmp word [rsi], '"'
        jne .o_cp
        add rsi, 2
    .o_cp:
        cmp ecx, 900
        jae .o_end
        mov ax, [rsi]
        test ax, ax
        jz .o_end
        cmp ax, '"'
        je .o_end
        cmp ax, ' '
        je .o_end
        mov [rdi], ax
        add rdi, 2
        add rsi, 2
        inc ecx
        jmp .o_cp
    .o_end:
        mov word [rdi], 0
        lea rax, [rel L_OUT]
        mov [rel g_outarg], rax

    .after_args:
    ; Use high-resolution tick count as random seed when --seed is not specified
    test qword [rel g_flags], 2
    jnz .have_seed
    sub rsp, 160
    call GetTickCount
    add rsp, 160
    imul eax, eax, 1103515245
    shr eax, 8
    mov [rel g_seed], rax
    .have_seed:

    ; ---- Decompress embedded LZMS poems ----
    lea rcx, [rel w_cabinet]
    API LoadLibraryW
    mov [rel g_cabmod], rax
    mov rcx, rax
    lea rdx, [rel a_createDec]
    API GetProcAddress
    mov [rel g_htmp], rax

    sub rsp, 160
    mov rcx, 5
    xor edx, edx
    lea r8, [rel g_dhandle]
    call [rel g_htmp]
    add rsp, 160
    test eax, eax
    jz .fatal

    mov rcx, [rel g_cabmod]
    lea rdx, [rel a_dec]
    API GetProcAddress
    mov [rel g_htmp], rax

    sub rsp, 160
    mov rcx, [rel g_dhandle]
    lea rdx, [rel poems_lzms]
    mov r8, COMP_SIZE
    lea r9, [rel L_RAW]
    mov qword [rsp+32], 16384
    lea rax, [rel g_outsize]
    mov [rsp+40], rax
    call [rel g_htmp]
    add rsp, 160
    test eax, eax
    jz .fatal

    mov rcx, [rel g_cabmod]
    lea rdx, [rel a_closeDec]
    API GetProcAddress
    sub rsp, 160
    mov rcx, [rel g_dhandle]
    call rax
    add rsp, 160
    sub rsp, 160
    mov rcx, [rel g_cabmod]
    call FreeLibrary
    add rsp, 160

    ; r12 = poem data base, r13 = current poem record
    lea r12, [rel L_RAW]
    mov rax, [rel g_seed]
    cqo
    mov rcx, 100
    idiv rcx
    mov rax, rdx
    test rax, rax
    jns .idx_pos
    add rax, 100
    .idx_pos:
    ; If user did not force --seed, ensure different poem from last run via last.idx
    test qword [rel g_flags], 2
    jnz .no_dedup
    mov ebx, eax                      ; ebx = candidate idx (0..99)
    lea rcx, [rel s_fixed_dir]
    xor edx, edx
    API CreateDirectoryW
    lea rsi, [rel s_fixed_last]
    lea rdi, [rel L_TMP_AREA+300]
    call wcopy_simple
    ; Read existing 4-byte last index
    sub rsp, 160
    lea rcx, [rel L_TMP_AREA+300]
    mov edx, 0x80000000
    mov r8d, 1
    xor r9d, r9d
    mov qword [rsp+32], 3
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileW
    add rsp, 160
    cmp rax, -1
    je .write_new_idx
    mov [rel g_htmp], rax
    sub rsp, 160
    mov rcx, rax
    lea rdx, [rel g_lastidx]
    mov r8d, 4
    lea r9, [rel g_outsize]
    mov qword [rsp+32], 0
    call ReadFile
    add rsp, 160
    sub rsp, 160
    mov rcx, [rel g_htmp]
    call CloseHandle
    add rsp, 160
    cmp dword [rel g_outsize], 4
    jne .write_new_idx
    mov eax, dword [rel g_lastidx]
    cmp eax, ebx
    jne .write_new_idx
    ; Same poem as last time -> advance by 1
    inc ebx
    cmp ebx, 100
    jl .write_new_idx
    xor ebx, ebx
    .write_new_idx:
    mov [rel g_lastidx], ebx
    sub rsp, 160
    lea rcx, [rel L_TMP_AREA+300]
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 2
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileW
    add rsp, 160
    cmp rax, -1
    je .no_dedup
    mov [rel g_htmp], rax
    sub rsp, 160
    mov rcx, rax
    lea rdx, [rel g_lastidx]
    mov r8d, 4
    lea r9, [rel g_outsize]
    mov qword [rsp+32], 0
    call WriteFile
    add rsp, 160
    sub rsp, 160
    mov rcx, [rel g_htmp]
    call CloseHandle
    add rsp, 160
    jmp .after_read_stub
    .no_dedup:
    mov ebx, eax
    .after_read_stub:
    mov eax, ebx
    imul rax, rax, 16
    lea r13, [r12 + rax]

    ; ---- DIB DC ----
    xor ecx, ecx
    API CreateCompatibleDC
    mov [rel g_hdc], rax

    lea r8, [rel L_TMP_AREA]
    xor eax, eax
    mov dword [r8], 40
    mov [r8+4], dword W
    mov [r8+8], dword BS
    mov word [r8+12], word 1
    mov word [r8+14], word 24

    sub rsp, 160
    mov rcx, [rel g_hdc]
    lea rdx, [rel L_TMP_AREA]
    xor r8d, r8d
    lea r9, [rel g_bits]
    mov qword [rsp+32], 0
    mov qword [rsp+40], 0
    call CreateDIBSection
    add rsp, 160
    mov [rel g_hbm], rax

    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov rdx, [rel g_hbm]
    call SelectObject
    add rsp, 160

    ; ---- Open BMP & write 54-byte header before strip loop ----
    mov rax, [rel g_outarg]
    test rax, rax
    jnz .open_target
    lea rcx, [rel s_fixed_dir]
    xor edx, edx
    API CreateDirectoryW
    lea rsi, [rel s_fixed_bmp]
    lea rdi, [rel L_OUT]
    call wcopy_simple
.open_target:
    sub rsp, 160
    lea rcx, [rel L_OUT]
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword [rsp+32], 2
    mov qword [rsp+40], 0x80
    mov qword [rsp+48], 0
    call CreateFileW
    add rsp, 160
    cmp rax, -1
    je .fatal
    mov [rel g_hfile], rax
    sub rsp, 160
    mov rcx, rax
    lea rdx, [rel bmp_hdr]
    mov r8d, 54
    lea r9, [rel g_outsize]
    mov qword [rsp+32], 0
    call WriteFile
    add rsp, 160

    ; Pre-create fonts once
    mov ecx, 46
    call mkfont
    mov [rel L_TMP_AREA+0], rax
    mov ecx, 42
    call mkfont
    mov [rel L_TMP_AREA+8], rax
    mov ecx, 29
    call mkfont
    mov [rel L_TMP_AREA+16], rax
    mov ecx, 20
    call mkfont
    mov [rel L_TMP_AREA+24], rax
    sub rsp, 160
    mov rcx, [rel g_hdc]
    mov edx, 1
    call SetBkMode
    add rsp, 160

    mov qword [rel g_band], 0
    .band_loop:
    cmp qword [rel g_band], 27
    jae .bands_done
    mov rax, 1040
    mov rcx, [rel g_band]
    imul rcx, BS
    sub rax, rcx
    mov [rel g_y0], rax
    call draw_strip
    sub rsp, 160
    mov rcx, [rel g_hfile]
    mov rdx, [rel g_bits]
    mov r8d, STRIP_BYTES
    lea r9, [rel g_outsize]
    mov qword [rsp+32], 0
    call WriteFile
    add rsp, 160
    inc qword [rel g_band]
    jmp .band_loop

.bands_done:
    sub rsp, 160
    mov rcx, [rel g_hfile]
    call CloseHandle
    add rsp, 160

    ; ---- 6. Apply wallpaper unless --out or --no-apply ----
    cmp qword [rel g_outarg], 0
    jnz .exit_ok
    mov rax, [rel g_flags]
    test rax, 1
    jnz .exit_ok

    ; SystemParametersInfoW(20, 0, path, 3)
    sub rsp, 160
    mov ecx, 20
    xor edx, edx
    lea r8, [rel L_OUT]
    mov r9d, 3
    call SystemParametersInfoW
    add rsp, 160

    ; RegSetKeyValueW(HKCU, subkey, L"BackgroundType", REG_DWORD, &zero, 4)
    sub rsp, 160
    mov rcx, 0xFFFFFFFF80000001
    lea rdx, [rel s_regpath]
    lea r8, [rel s_bgtype]
    mov r9d, 4
    lea rax, [rel zero_dword]
    mov [rsp+32], rax
    mov qword [rsp+40], 4
    call RegSetKeyValueW
    add rsp, 160

    .exit_ok:
    xor ecx, ecx
    sub rsp, 160
    call ExitProcess
    add rsp, 160

    .fatal:
    mov ecx, 20
    sub rsp, 160
    call ExitProcess
    add rsp, 160

; ---- Helpers (leaf / clean stack) ----
; clamp_reg: input edx signed int -> output al = clamp(edx, 0, 255), preserves other regs except rax
clamp_reg:
    mov eax, edx
    cmp eax, 0
    jns .c1
    xor eax, eax
.c1:
    cmp eax, 255
    jle .c2
    mov eax, 255
.c2:
    ret

; wcopy_simple(rsi=src, rdi=dst) copy until NUL
wcopy_simple:
    mov ax, [rsi]
    mov [rdi], ax
    add rsi, 2
    add rdi, 2
    test ax, ax
    jnz wcopy_simple
    ret

; wcat_simple(rsi=suffix, rdi=dst) append
wcat_simple:
    cmp word [rdi], 0
    je .cat
    add rdi, 2
    jmp wcat_simple
.cat:
    mov ax, [rsi]
    mov [rdi], ax
    add rsi, 2
    add rdi, 2
    test ax, ax
    jnz .cat
    ret

; wcut_last_slash(rdi=wide str) replace last '\' with 0
wcut_last_slash:
    mov rdx, rdi
    xor rcx, rcx
.lp:
    mov ax, [rdi]
    test ax, ax
    jz .done
    cmp ax, '\'
    jne .cont
    mov rcx, rdi
.cont:
    add rdi, 2
    jmp .lp
.done:
    test rcx, rcx
    jz .ret
    mov word [rcx], 0
.ret:
    ret

section .data
align 16
s_noapply:  dw '-','-','n','o','-','a','p','p','l','y',0
s_seed:     dw '-','-','s','e','e','d',0
s_out:      dw '-','-','o','u','t',0
s_kaiti:    dw 0x534e,0x6587,0x6977,0x4f53,0
w_cabinet:  dw 'c','a','b','i','n','e','t','.','d','l','l',0
a_createDec: db 'CreateDecompressor',0
a_dec:      db 'Decompress',0
a_closeDec: db 'CloseCompressor',0
s_fixed_dir: dw 68,58,92,80,111,101,116,114,121,77,105,110,105,0
s_fixed_bmp: dw 68,58,92,80,111,101,116,114,121,77,105,110,105,92,112,111,101,109,45,119,97,108,108,112,97,112,101,114,46,98,109,112,0
s_fixed_last: dw 68,58,92,80,111,101,116,114,121,77,105,110,105,92,112,111,101,109,95,108,97,115,116,46,105,100,120,0
w_local:    dw 'L','O','C','A','L','A','P','P','D','A','T','A',0
s_dirname: dw 92,80,111,101,116,114,121,77,105,110,105,0
s_bmpname: dw 92,119,97,108,108,112,97,112,101,114,46,98,109,112,0
s_lastfile: dw 92,108,97,115,116,46,105,100,120,0
s_regpath:  dw 'S','o','f','t','w','a','r','e','\','M','i','c','r','o','s','o','f','t','\','W','i','n','d','o','w','s','\','C','u','r','r','e','n','t','V','e','r','s','i','o','n','\','E','x','p','l','o','r','e','r','\','W','a','l','l','p','a','p','e','r','s',0
s_bgtype:   dw 'B','a','c','k','g','r','o','u','n','d','T','y','p','e',0
zero_dword: dd 0

align 8
mtn_base:  dd 820, 885, 950, 1020
mtn_f1:    dq 0.0042, 0.0036, 0.0031, 0.0048
mtn_a1:    dq 38.0, 52.0, 48.0, 36.0
mtn_p1:    dq 0.4, 1.9, 3.1, 4.4
mtn_f2:    dq 0.0125, 0.0110, 0.0120, 0.0155
mtn_a2:    dq 16.0, 20.0, 18.0, 14.0
mtn_p2:    dq 1.3, 0.7, 2.4, 3.3
mtn_alpha: dd 24, 40, 60, 78
mtn_fade:  dd 150, 175, 195, 220
mtn_inkB:  db 200, 175, 148, 112
mtn_inkG:  db 203, 180, 154, 120
mtn_inkR:  db 205, 184, 160, 128

align 4
bird_pts:
    dd 330,212, 342,206, 354,212
    dd 382,220, 394,214, 406,220
    dd 434,226, 444,221, 454,226
    dd 292,222, 302,217, 312,222

align 4
bmp_hdr:
    db 'B','M'
    dd 54 + STRIDE*H
    dw 0, 0
    dd 54
    dd 40
    dd W
    dd H
    dw 1
    dw 24
    dd 0
    dd STRIDE*H
    dd 3780, 3780
    dd 0, 0

align 8
poems_lzms:
    incbin "poems_lzms.bin"
