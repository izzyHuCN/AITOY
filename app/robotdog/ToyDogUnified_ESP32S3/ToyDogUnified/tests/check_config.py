#!/usr/bin/env python3
"""网络配置正例及空密码编译拒绝测试；使用本地C++17编译器。"""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory() as directory:
    source=Path(directory)/"config.cpp"
    source.write_text('#include "src/hardware/NetworkConfig.h"\nint main(){}')
    arguments=["c++","-std=c++17","-I"+str(ROOT),"-I"+str(ROOT/"tests/stubs"),"-fsyntax-only",str(source)]
    assert subprocess.run(arguments,capture_output=True).returncode==0
    for name in ("TOYDOG_OTA_PASSWORD","TOYDOG_TELNET_PASSWORD"):
        result=subprocess.run(arguments+['-D'+name+'=""'],capture_output=True,text=True)
        assert result.returncode!=0 and "password cannot be empty" in result.stderr
print("PASS: valid NetworkConfig and rejection of empty OTA/Telnet passwords")
