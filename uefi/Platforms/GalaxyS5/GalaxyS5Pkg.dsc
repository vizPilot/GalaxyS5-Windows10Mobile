[Defines]
  PLATFORM_NAME                  = GalaxyS5
  PLATFORM_GUID                  = 9f2c7b14-4d8a-4e21-8b3a-150550000001
  PLATFORM_VERSION               = 0.1
  DSC_SPECIFICATION              = 0x00010019
  OUTPUT_DIRECTORY               = Build/$(PLATFORM_NAME)
  SUPPORTED_ARCHITECTURES        = ARM
  BUILD_TARGETS                  = DEBUG|RELEASE
  SKUID_IDENTIFIER               = DEFAULT
  FLASH_DEFINITION               = Platforms/$(PLATFORM_NAME)/$(PLATFORM_NAME)Pkg.fdf

  DEFINE USE_SCREEN_FOR_SERIAL_OUTPUT = TRUE
  DEFINE AUTO_TWRP_COOKIE             = FALSE
  DEFINE PHASE_C2_DAILY               = FALSE
  DEFINE A1_AUDIO                     = FALSE
  DEFINE A4_CODEC                     = FALSE
  DEFINE S1_SPK                       = FALSE
  DEFINE L1_ALS                       = FALSE
  DEFINE M1_SDCARD                    = FALSE
  DEFINE SIM1_MODEM                   = FALSE
  DEFINE CAM1_REAR                    = FALSE
  DEFINE PEP_CLOSE_RPM                = FALSE
  DEFINE DSDT_AML                     = MSM8974Pkg/AcpiTables/GalaxyS5_DSDT_PhaseP1_PEP.aml

!include MSM8974Pkg/CommonDsc.dsc.inc

[BuildOptions.common]
  GCC:*_*_ARM_CC_FLAGS = -DDISPLAY_ENABLE_AUTOREFRESH=1
!if $(AUTO_TWRP_COOKIE) == TRUE
  *_*_ARM_CC_FLAGS = -DAUTO_TWRP_COOKIE=1
!endif
!if $(PHASE_C2_DAILY) == TRUE
  *_*_ARM_CC_FLAGS = -DPHASE_C2_DAILY=1
!endif
!if $(A1_AUDIO) == TRUE
  *_*_ARM_CC_FLAGS = -DA1_AUDIO=1
!endif
!if $(A4_CODEC) == TRUE
  *_*_ARM_CC_FLAGS = -DA4_CODEC=1
!endif
!if $(S1_SPK) == TRUE
  *_*_ARM_CC_FLAGS = -DS1_SPK=1
!endif
!if $(L1_ALS) == TRUE
  *_*_ARM_CC_FLAGS = -DL1_ALS=1
!endif
!if $(M1_SDCARD) == TRUE
  *_*_ARM_CC_FLAGS = -DM1_SDCARD=1
!endif
!if $(SIM1_MODEM) == TRUE
  *_*_ARM_CC_FLAGS = -DSIM1_MODEM=1
!endif
!if $(CAM1_REAR) == TRUE
  *_*_ARM_CC_FLAGS = -DCAM1_REAR=1
!endif
!if $(PEP_CLOSE_RPM) == TRUE
  *_*_ARM_CC_FLAGS = -DPEP_CLOSE_RPM=1
!endif

[PcdsFixedAtBuild.common]
  # System Memory (Bank 0 = 0x00000000..0x60000000; Bank 1 = 0x80000000..0xDE700000 in DeviceMemoryMap.h)
  gArmTokenSpaceGuid.PcdSystemMemoryBase|0x00000000
  gArmTokenSpaceGuid.PcdSystemMemorySize|0x60000000

  # Galaxy S5 LK cont_splash framebuffer base (from stock fdt_0.dtb & msm8974-mdss.dtsi)
  gMSM8974PkgTokenSpaceGuid.PcdMipiFrameBufferAddress|0x03200000

  # SMBIOS
  gMSM8974PkgTokenSpaceGuid.PcdSmbiosSystemModel|"Galaxy S5"
  gMSM8974PkgTokenSpaceGuid.PcdSmbiosSystemRetailModel|"Galaxy S5 G900M"

  # Raise UEFI Variable max size to hold 14,538-byte SecureBootPolicy_test.p7b (CurrentPolicy) + db
  gEfiMdeModulePkgTokenSpaceGuid.PcdMaxVariableSize|0x8000
  gEfiMdeModulePkgTokenSpaceGuid.PcdVariableStoreSize|0x20000
