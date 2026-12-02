        org 0100h
        lxi h,0080h     ; CP/M command tail: length followed by text.
        mov b,m
        inx h
skip:   mov a,b
        ora a
        jz done
        mov a,m
        cpi 32
        jnz print
        inx h
        dcr b
        jmp skip
print:  mov e,m
        push b
        push h
        mvi c,2
        call 5
        pop h
        pop b
        inx h
        dcr b
        jnz print
done:   lxi d,newline
        mvi c,9
        call 5
        ret
newline: db 13,10,'$'
