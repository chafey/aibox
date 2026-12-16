
nvidia-smi --query-gpu=name --format=csv,noheader
nvidia-smi --query-gpu=ecc.mode.current --format=csv
echo "default memory clockL 14001 MHz"
nvidia-smi --query-gpu=clocks.max.memory --format=csv
nvidia-smi --query-gpu=power.limit --format=csv
nvidia-smi --query-gpu=power.max_limit --format=csv
nvidia-smi --query-gpu=clocks.max.graphics --format=csv
nvidia-smi --query-gpu=clocks.gr --format=csv
