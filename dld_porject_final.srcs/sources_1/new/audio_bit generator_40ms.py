import numpy as np
import wave
from scipy.fft import rfft

def preprocess_audio(
    input_wav, output_coe, window_ms=20, num_valves=7, perc_threshold=75
):
    # --- 1) Read WAV ---
    with wave.open("wav_files/"+input_wav, "rb") as wav:
        fs = wav.getframerate()
        n = wav.getnframes()
        data = np.frombuffer(wav.readframes(n), dtype=np.int16)
        ch = wav.getnchannels()
    if ch == 2:
        data = data.reshape(-1, 2).mean(axis=1)

    # --- 2) Windowing & FFT band energies ---
    win_size = int(fs * window_ms / 1000)
    n_windows = len(data) // win_size
    all_bands = np.zeros((n_windows, num_valves))

    for i in range(n_windows):
        seg = data[i * win_size : (i + 1) * win_size]
        if len(seg) < win_size:
            seg = np.pad(seg, (0, win_size - len(seg)))
        # FFT
        mags = np.abs(rfft(seg * np.hanning(win_size)))
        half = len(mags)
        band_size = half // num_valves
        for j in range(num_valves):
            start = j * band_size
            end = start + band_size
            all_bands[i, j] = mags[start:end].mean()

    # --- 3) Compute per-band percentile thresholds ---
    thresholds = np.percentile(all_bands, perc_threshold, axis=0)

    # --- 4) Generate binary patterns ---
    patterns = (all_bands > thresholds).astype(int)

    # --- 5) Write .COE, skipping every other line ---
    with open(output_coe, "w") as f:
        for i in range(0, n_windows, 2):  # Step by 2 to skip every other line
            if i >= n_windows:
                break
            row = patterns[i]
            bits = "".join(str(b) for b in row)
            suffix = "," if i < n_windows - 2 else ";"
            f.write(bits + suffix + "\n")
    return patterns
for i in range(10):
    preprocess_audio("audio"+str(i)+".wav", "audio"+str(i)+".coe")