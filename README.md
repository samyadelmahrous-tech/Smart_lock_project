# Smart_lock_project
Smart Lock System using ATmega32, LCD and Keypad.
# Smart Lock System Using ATmega32

## 1. Project Overview
The Smart Lock System is an electronic security system designed to provide controlled access using a keypad password and voice authentication.

The system is based on the ATmega32 microcontroller.

## 2. Main Features
- Password authentication using a 4x4 keypad.
- LCD display for user instructions and system messages.
- Voice authentication through a Bluetooth UART communication interface.
- Three password attempts before permanent lock mode.
- Buzzer for audio alerts.
- LED indicators for system status.

## 3. Hardware Components
- ATmega32 Microcontroller
- 4x4 Keypad
- LCD Display with I2C Interface
- Bluetooth Module
- Buzzer
- LEDs

## 4. Software
- Microchip Studio
- AVR Assembly Language
- Intel HEX file format

## 5. Password Authentication
The user enters a four-digit password using the keypad. The system checks the entered password and allows access to the next authentication stage if it is correct.

After three incorrect attempts, the system enters permanent lock mode.

## 6. Voice Authentication
After successful password verification, the system enters the voice authentication phase and waits for data through the UART communication interface.

## 7. Project Files
- `Smart_Lock.asm` – Assembly source code.
- `AssemblerApplication3.hex` – Compiled HEX file.
- `Project_Report.pdf` – Project documentation.

## 8. Development Team
This project was developed as an academic engineering project.
