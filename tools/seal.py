import sys
import base64
from nacl.public import PublicKey, SealedBox

key = base64.b64decode(sys.argv[1])
value = sys.argv[2]
sealed = SealedBox(PublicKey(key)).encrypt(value.encode('utf-8'))
print(base64.b64encode(sealed).decode())
