        org 0100h
        lxi d,title
        mvi c,9
        call 5
        mvi c,12        ; Query the version byte from BDOS.
        call 5
        push psw
        rrc
        rrc
        rrc
        rrc
        call digit
        mvi e,'.'
        mvi c,2
        call 5
        pop psw
        call digit
        lxi d,newline
        mvi c,9
        call 5
        ret
digit:  ani 0fh
        adi '0'
        mov e,a
        mvi c,2
        jmp 5
title:  db 'CP/M $'
newline: db 13,10,'$'
