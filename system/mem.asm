        org 0100h
        lxi d,info
        mvi c,9
        call 5
        lhld 0006h      ; Live target of the CP/M call at 0005h.
        mov a,h
        push h
        call hexbyte
        pop h
        mov a,l
        call hexbyte
        lxi d,suffix
        mvi c,9
        call 5
        ret

hexbyte: push psw
        rrc
        rrc
        rrc
        rrc
        call nibble
        pop psw
nibble: ani 0fh
        adi '0'
        cpi 58
        jc print
        adi 7
print:  mov e,a
        mvi c,2
        jmp 5

info:   db 'Guest RAM: 16 KiB (0000-3FFFh)',13,10
        db 'Program load: 0100h',13,10
        db 'BDOS entry: $'
suffix: db 'h',13,10,'$'
