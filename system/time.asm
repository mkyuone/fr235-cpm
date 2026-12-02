        org 0100h
        lxi h,stamp
        in 0f0h         ; Capture the clock once and read the hour.
        cpi 24
        jnc noclock
        call digits
        inx h           ; Skip the colon.
        in 0f1h         ; Read the minute from the same snapshot.
        call digits
        inx h
        in 0f2h         ; Read the second from the same snapshot.
        call digits
        lxi d,stamp
        jmp print
noclock: lxi d,missing
print:  mvi c,9
        jmp 5

digits: mvi b,'0'
tens:   cpi 10
        jc units
        sui 10
        inr b
        jmp tens
units:  mov m,b
        inx h
        adi '0'
        mov m,a
        inx h
        ret

stamp:  db '00:00:00',13,10,'$'
missing: db 'Clock unavailable',13,10,'$'
