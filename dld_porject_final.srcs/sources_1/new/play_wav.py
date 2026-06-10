import serial
import time
import os
import pygame

# Configure serial port (adjust port and baud rate to match your setup)
SER_PORT = 'COM19'  # Change to your serial port (e.g., '/dev/ttyUSB0' on Linux)
BAUD_RATE = 9600    # Match the UART baud rate from uart_tx.v

# Directory containing WAV files
WAV_DIR = "wav_files"  # Ensure this directory contains audio0.wav to audio3.wav

# Initialize pygame mixer for audio playback
pygame.mixer.init()

# Initialize serial connection
try:
    ser = serial.Serial(SER_PORT, BAUD_RATE, timeout=0.1)
    print(f"Connected to {SER_PORT} at {BAUD_RATE} baud")
except serial.SerialException as e:
    print(f"Failed to connect to {SER_PORT}: {e}")
    exit()

# Variable to track current audio selection and playback state
current_audio = None
sound = None
received_data = bytearray()  # Buffer to collect bytes

def play_audio(audio_select):
    global current_audio, sound
    # Stop any previous playback
    if sound is not None and pygame.mixer.get_busy():
        sound.stop()
        print(f"Stopped previous audio: {current_audio}")

    current_audio = audio_select

    # Construct WAV file path
    wav_file = os.path.join(WAV_DIR, f"audio{audio_select}.wav")
    if os.path.exists(wav_file):
        print(f"Playing audio number {audio_select} from: {wav_file}")
        try:
            sound = pygame.mixer.Sound(wav_file)
            sound.play()  # Non-blocking playback
        except Exception as e:
            print(f"Error playing {wav_file}: {e}")
            current_audio = None
            sound = None
    else:
        print(f"WAV file for audio {audio_select} not found!")
        current_audio = None
        sound = None

try:
    print(f"Listening for data on {SER_PORT}...")
    while True:
        if ser.in_waiting > 0:
            data = ser.read(ser.in_waiting)  # Read all available bytes
            if data:
                received_data.extend(data)
                print(f"Raw bytes received: {list(received_data)}")  # Debug raw bytes

                # Process complete byte (1 byte per transmission)
                if len(received_data) >= 1:
                    byte_value = received_data[0]
                    if byte_value & 0xF0 == 0x00:  # Check if upper 4 bits are 0
                        audio_select = byte_value & 0x0F
                        print(f"Received audio number: {audio_select}")
                        play_audio(audio_select)
                    else:
                        print(f"Received test byte: 0x{byte_value:02x}")
                    received_data = bytearray()  # Clear buffer after processing

        # Check if audio has finished to clear current_audio
        if sound is not None and not pygame.mixer.get_busy():
            print(f"Audio {current_audio} finished playing")
            current_audio = None
            sound = None

        time.sleep(0.01)  # Reduce CPU usage

except KeyboardInterrupt:
    print("Stopped by user")
    if ser.is_open:
        ser.close()

except serial.SerialException as e:
    print(f"Serial error: {e}")

finally:
    if ser.is_open:
        ser.close()
    pygame.mixer.quit()