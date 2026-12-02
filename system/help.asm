        org 0100h
        lxi d,text
        mvi c,9
        call 5
        ret
text:   db 'FR235 CP/M commands',13,10
        db 'DIR       List files',13,10
        db 'TYPE file Show a text file',13,10
        db 'CLS       Clear the screen',13,10
        db 'MEM       Show guest memory',13,10
        db 'ECHO text Print text',13,10
        db 'VER       Show CP/M version',13,10
        db 'TIME      Show local time',13,10
        db 'REBOOT    Warm boot CP/M',13,10
        db 'DDT       Open the debugger',13,10
        db 'ED file   Edit a text file',13,10
        db 'BASIC     Open Tiny BASIC',13,10
        db 'HELP      Show this list',13,10,'$'
