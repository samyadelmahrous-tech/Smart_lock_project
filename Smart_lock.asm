.include "m32def.inc"

.dseg
.org SRAM_START
pass_buffer:    .byte 5

.cseg
.org 0x00
    rjmp reset_handler

.org 0x0050
msg_enter:    .db "Enter Pass: ", 0, 0
msg_trial2:   .db "Start Trial 2", 0
msg_trial3:   .db "Start Trial 3", 0
msg_wrong:    .db "Wrong Pass! ", 0, 0
msg_phasex:   .db "Voice Phase X", 0
msg_voice_ok: .db "Voice Accepted", 0, 0
msg_lock:     .db "Permanent Lock", 0, 0
msg_wrong_v:  .db "Wrong Voice!  ", 0, 0

reset_handler:
    .equ LCD_ADDR_W = 0x4E 

    ldi r16, high(RAMEND)
    out SPH, r16
    ldi r16, low(RAMEND)
    out SPL, r16

    ; إعدادات المخارج (PC2=Green, PC3=Red, PC4=Buzzer, PC5=Servo LED)
    ldi r16, (1<<2) | (1<<3) | (1<<4) | (1<<5) 
    out DDRC, r16
    ldi r16, 0x00
    out PORTC, r16

    ldi r16, 0x0F
    out DDRA, r16
    ldi r16, 0xFF
    out PORTA, r16

    ; تهيئة UART للبلوتوث
    ldi r16, (1<<U2X)
    out UCSRA, r16
    ldi r16, 12
    out UBRRL, r16
    ldi r16, 0
    out UBRRH, r16
    ldi r16, (1<<RXEN) | (1<<TXEN)
    out UCSRB, r16
    ldi r16, (1<<URSEL) | (1<<UCSZ1) | (1<<UCSZ0)
    out UCSRC, r16

    rcall delay_long

    ; تهيئة شاشة LCD
    ldi r16, 0x00
    out TWSR, r16
    ldi r16, 0x0C
    out TWBR, r16
    ldi r16, (1<<TWEN)
    out TWCR, r16
    rcall delay_long

    ldi r24, 0x30
    rcall LCD_Write_Nibble_Cmd
    rcall delay_long
    ldi r24, 0x30
    rcall LCD_Write_Nibble_Cmd
    rcall delay_long
    ldi r24, 0x30
    rcall LCD_Write_Nibble_Cmd
    rcall delay_long
    ldi r24, 0x20
    rcall LCD_Write_Nibble_Cmd
    rcall delay_long
    ldi r24, 0x28
    rcall LCD_Command
    ldi r24, 0x0C
    rcall LCD_Command

    ldi r22, 1 

start_trial:
    rcall LCD_Clear
    cpi r22, 1
    breq show_enter
    cpi r22, 2
    breq show_trial2
    cpi r22, 3
    breq show_trial3

show_trial2:
    ldi ZL, low(2*msg_trial2)
    ldi ZH, high(2*msg_trial2)
    rcall LCD_Print_String
    rcall delay_2sec
    rcall LCD_Clear
    rjmp show_enter

show_trial3:
    ldi ZL, low(2*msg_trial3)
    ldi ZH, high(2*msg_trial3)
    rcall LCD_Print_String
    rcall delay_2sec
    rcall LCD_Clear

show_enter:
    ldi ZL, low(2*msg_enter)
    ldi ZH, high(2*msg_enter)
    rcall LCD_Print_String
    ldi r24, 0xC0
    rcall LCD_Command

    ldi r23, 0 
    ldi XL, low(pass_buffer)
    ldi XH, high(pass_buffer)

input_loop:
    rcall Get_Key
    rcall Beep
    
    cpi r24, '*'
    breq start_trial
    cpi r24, 'C'
    breq start_trial
    
    cpi r24, 'B'
    breq handle_backspace

    cpi r24, '#'
    breq check_pass
    cpi r24, 'D'
    breq check_pass

    cpi r23, 4
    brsh input_loop
    
    st X+, r24
    inc r23
    ldi r24, '*'
    rcall LCD_Char
    rjmp input_loop

handle_backspace:
    cpi r23, 0          
    breq input_loop
    dec r23             
    sbiw X, 1           
    
    ldi r24, 0x10       
    rcall LCD_Command
    ldi r24, ' '        
    rcall LCD_Char
    ldi r24, 0x10       
    rcall LCD_Command
    rjmp input_loop

check_pass:
    cpi r23, 4          
    brne wrong_pass     

    ldi XL, low(pass_buffer)
    ldi XH, high(pass_buffer)

    ld r16, X+
    cpi r16, '0'
    brne wrong_pass
    ld r16, X+
    cpi r16, '0'
    brne wrong_pass
    ld r16, X+
    cpi r16, '8'
    brne wrong_pass
    ld r16, X+
    cpi r16, '0'
    brne wrong_pass

    rjmp phase_x

wrong_pass:
    rcall LCD_Clear
    ldi ZL, low(2*msg_wrong)
    ldi ZH, high(2*msg_wrong)
    rcall LCD_Print_String
    
    sbi PORTC, 3        
    rcall delay_2sec
    cbi PORTC, 3        

    inc r22             
    cpi r22, 4          
    breq permanent_lock_jump
    rjmp start_trial    

permanent_lock_jump:
    rjmp permanent_lock

; =========================================
; مرحلة بصمة الصوت (غير حاصرة - تستقبل البلوتوث وتفحص الكيبورد بذكاء)
; =========================================
phase_x:
    rcall LCD_Clear
    ldi ZL, low(2*msg_phasex)
    ldi ZH, high(2*msg_phasex)
    rcall LCD_Print_String
    
    sbi PORTC, 2        ; الليد الأخضر منور
    rcall UART_Flush    ; تفريغ المخلفات القديمة

voice_poll_loop:
    ; 1. فحص هل وصلت داتا من البلوتوث (صوت أو ترمنال)
    in r16, UCSRA
    sbrs r16, RXC
    rjmp check_cancel_keys  ; لو مفيش بلوتوث، افحص أزرار الإلغاء بسرعة

    in r24, UDR         ; استلام الحرف فوراً
    rjmp voice_accepted ; فتح الخزنة

check_cancel_keys:
    ; 2. فحص سريع غير حاصر لزرار * أو C للرجوع للقائمة الرئيسية
    ldi r16, 0xF7
    out PORTA, r16
    nop
    in r17, PINA
    sbrs r17, 4         ; هل تم ضغط *؟
    rjmp start_trial
    sbrs r17, 6         ; هل تم ضغط C؟
    rjmp start_trial

    rjmp voice_poll_loop

voice_accepted:
    rcall LCD_Clear
    ldi ZL, low(2*msg_voice_ok)
    ldi ZH, high(2*msg_voice_ok)
    rcall LCD_Print_String
    
    sbi PORTC, 5        ; تشغيل ليد السيرفو

wait_for_a_reset:
    rcall Get_Key       
    cpi r24, 'A'        
    brne wait_for_a_reset 
    
    cbi PORTC, 2        
    cbi PORTC, 5        
    ldi r22, 1          
    rjmp start_trial

permanent_lock:
    rcall LCD_Clear
    ldi ZL, low(2*msg_lock)
    ldi ZH, high(2*msg_lock)
    rcall LCD_Print_String
    
    sbi PORTC, 3        
    sbi PORTC, 4        
    
lock_loop:
    rcall Get_Key       
    cpi r24, 'A'        
    brne lock_loop      
    
    cbi PORTC, 3        
    cbi PORTC, 4        
    ldi r22, 1          
    rjmp start_trial    

; =========================================
; دوال الاستقبال والتفريغ والمساعدة
; =========================================
UART_Receive:
    in r16, UCSRA
    sbrs r16, RXC
    rjmp UART_Receive
    in r24, UDR
    ret

UART_Flush:
    in r16, UCSRA
    sbrs r16, RXC
    ret
    in r24, UDR
    rjmp UART_Flush

LCD_Print_String:
print_loop:
    lpm r24, Z+
    tst r24
    breq print_end
    rcall LCD_Char
    rjmp print_loop
print_end:
    ret

LCD_Clear:
    ldi r24, 0x01
    rcall LCD_Command
    rcall delay_long
    ret

Beep:
    sbi PORTC, 4
    ldi r18, 2
b1: ldi r19, 250
b2: dec r19
    brne b2
    dec r18
    brne b1
    cbi PORTC, 4
    ret

Get_Key:
scan_start:
    ldi r16, 0xFE
    out PORTA, r16
    nop
    in r17, PINA
    sbrs r17, 4
    ldi r24, '1'
    sbrs r17, 4
    rjmp key_pressed
    sbrs r17, 5
    ldi r24, '2'
    sbrs r17, 5
    rjmp key_pressed
    sbrs r17, 6
    ldi r24, '3'
    sbrs r17, 6
    rjmp key_pressed
    sbrs r17, 7
    ldi r24, 'A'
    sbrs r17, 7
    rjmp key_pressed

    ldi r16, 0xFD
    out PORTA, r16
    nop
    in r17, PINA
    sbrs r17, 4
    ldi r24, '4'
    sbrs r17, 4
    rjmp key_pressed
    sbrs r17, 5
    ldi r24, '5'
    sbrs r17, 5
    rjmp key_pressed
    sbrs r17, 6
    ldi r24, '6'
    sbrs r17, 6
    rjmp key_pressed
    sbrs r17, 7
    ldi r24, 'B'
    sbrs r17, 7
    rjmp key_pressed

    ldi r16, 0xFB
    out PORTA, r16
    nop
    in r17, PINA
    sbrs r17, 4
    ldi r24, '7'
    sbrs r17, 4
    rjmp key_pressed
    sbrs r17, 5
    ldi r24, '8'
    sbrs r17, 5
    rjmp key_pressed
    sbrs r17, 6
    ldi r24, '9'
    sbrs r17, 6
    rjmp key_pressed
    sbrs r17, 7
    ldi r24, 'C'
    sbrs r17, 7
    rjmp key_pressed

    ldi r16, 0xF7
    out PORTA, r16
    nop
    in r17, PINA
    sbrs r17, 4
    ldi r24, '*'
    sbrs r17, 4
    rjmp key_pressed
    sbrs r17, 5
    ldi r24, '0'
    sbrs r17, 5
    rjmp key_pressed
    sbrs r17, 6
    ldi r24, '#'
    sbrs r17, 6
    rjmp key_pressed
    sbrs r17, 7
    ldi r24, 'D'
    sbrs r17, 7
    rjmp key_pressed
    rjmp scan_start

key_pressed:
    rcall delay_long
wait_release:
    in r17, PINA
    andi r17, 0xF0
    cpi r17, 0xF0
    brne wait_release
    rcall delay_long
    ret

I2C_Start:
    ldi r16, (1<<TWINT)|(1<<TWSTA)|(1<<TWEN)
    out TWCR, r16
wait_start:
    in r16, TWCR
    sbrs r16, TWINT
    rjmp wait_start
    ret

I2C_Write:
    out TWDR, r20
    ldi r16, (1<<TWINT)|(1<<TWEN)
    out TWCR, r16
wait_write:
    in r16, TWCR
    sbrs r16, TWINT
    rjmp wait_write
    ret

I2C_Stop:
    ldi r16, (1<<TWINT)|(1<<TWEN)|(1<<TWSTO)
    out TWCR, r16
    ret

LCD_Write_Nibble_Cmd:
    mov r25, r24
    andi r25, 0xF0
    ori r25, 0x08       
    rcall I2C_Start
    ldi r20, LCD_ADDR_W
    rcall I2C_Write
    mov r20, r25
    ori r20, 0x04       
    rcall I2C_Write
    mov r20, r25
    andi r20, 0xFB      
    rcall I2C_Write
    rcall I2C_Stop
    ret

LCD_Command:
    mov r15, r24
    rcall LCD_Write_Nibble_Cmd
    swap r15
    mov r24, r15
    rcall LCD_Write_Nibble_Cmd
    rcall delay_long
    ret

LCD_Char:
    mov r15, r24
    mov r25, r15
    andi r25, 0xF0
    ori r25, 0x09       
    rcall I2C_Start
    ldi r20, LCD_ADDR_W
    rcall I2C_Write
    mov r20, r25
    ori r20, 0x04       
    rcall I2C_Write
    mov r20, r25
    andi r20, 0xFB      
    rcall I2C_Write
    rcall I2C_Stop

    swap r15
    mov r25, r15
    andi r25, 0xF0
    ori r25, 0x09       
    rcall I2C_Start
    ldi r20, LCD_ADDR_W
    rcall I2C_Write
    mov r20, r25
    ori r20, 0x04       
    rcall I2C_Write
    mov r20, r25
    andi r20, 0xFB      
    rcall I2C_Write
    rcall I2C_Stop
    rcall delay_long
    ret

.def r22_d = r19 

delay_long:
    ldi r21, 200
L3: ldi r22_d, 250   
L4: dec r22_d
    brne L4
    dec r21
    brne L3
    ret

delay_2sec:
    ldi r18, 15
d2s1:
    rcall delay_long
    dec r18
    brne d2s1
    ret
