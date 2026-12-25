# opal-service.mk - adds the opal service to a product:
#   $(call inherit-product, vendor/example/opal/service/opal-service.mk)
PRODUCT_PACKAGES += \
    org.example.opal \
    opal-service \
    OpalResources \
    OpalOverlay \
    OpalDemo

# The jar joins SYSTEMSERVERCLASSPATH and is compiled ahead of time for system_server.
PRODUCT_SYSTEM_SERVER_JARS += \
    system_ext:opal-service

SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += \
    vendor/example/opal/service/sepolicy/private
