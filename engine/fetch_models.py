from concurrent.futures import ThreadPoolExecutor


files = [
    "acestep-v15-turbo-Q4_K_M.gguf",
    "Qwen3-Embedding-0.6B-Q8_0.gguf",
    "vae-BF16.gguf",
    "acestep-5Hz-lm-0.6B-Q8_0.gguf",
]


def fetch(name):
    from huggingface_hub import hf_hub_download
    print(hf_hub_download("Serveurperso/ACE-Step-1.5-GGUF", name, local_dir=".ace/models"), flush=True)


if __name__ == "__main__":
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(fetch, files))
