/* stub.c - the names of libvm_payload.so, for the linker only: the real library is in Microdroid.
 * See packages/modules/Virtualization/libs/libvm_payload/include/vm_payload.h in the sources. */

/* AVmPayload_notifyPayloadReady: tell the application that the payload accepts requests */
void AVmPayload_notifyPayloadReady(void) {}

/* AVmPayload_getVmInstanceSecret: derive a secret of this instance from an identifier */
void AVmPayload_getVmInstanceSecret(void) {}

/* AVmPayload_getEncryptedStoragePath: directory of the encrypted disk, or a null pointer */
void AVmPayload_getEncryptedStoragePath(void) {}

/* AVmPayload_getApkContentsPath: directory where the files of the APK are visible */
void AVmPayload_getApkContentsPath(void) {}

/* AVmPayload_isNewInstance: is this the first start of the instance? */
void AVmPayload_isNewInstance(void) {}
