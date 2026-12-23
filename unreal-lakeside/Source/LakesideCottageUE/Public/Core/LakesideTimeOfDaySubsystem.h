#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideTimeOfDaySubsystem.generated.h"

UENUM(BlueprintType)
enum class ELakesideTimePreset : uint8
{
	Day UMETA(DisplayName = "Day"),
	Dusk UMETA(DisplayName = "Dusk"),
	BlueHour UMETA(DisplayName = "BlueHour")
};

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnLakesideTimePresetChanged, ELakesideTimePreset, NewPreset, FText, DisplayName);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnLakesideDisplaySettingsChanged, float, BrightnessOffsetEV, float, ContrastScale);

/**
 * Manages Day / Dusk / BlueHour lighting presets and balanced auto-exposure
 * (always AEM_Histogram, never AEM_MANUAL) so turning toward the sea or
 * emerging onto the lake never flashbangs the player.
 * Also persists player brightness and contrast adjustments in the save slot.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideTimeOfDaySubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void OnWorldBeginPlay(UWorld& InWorld) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|TimeOfDay")
	void ApplyPreset(ELakesideTimePreset Preset);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|TimeOfDay")
	void CyclePreset();

	UFUNCTION(BlueprintPure, Category = "Lakeside|TimeOfDay")
	ELakesideTimePreset GetCurrentPreset() const { return CurrentPreset; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|TimeOfDay")
	static FText GetPresetDisplayName(ELakesideTimePreset Preset);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Display")
	void AdjustBrightness(float DeltaEV);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Display")
	void AdjustContrast(float Delta);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Display")
	void ResetDisplaySettings();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Display")
	float GetBrightnessOffsetEV() const { return BrightnessOffsetEV; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Display")
	float GetContrastScale() const { return ContrastScale; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|TimeOfDay")
	FOnLakesideTimePresetChanged OnTimePresetChanged;

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Display")
	FOnLakesideDisplaySettingsChanged OnDisplaySettingsChanged;

private:
	void ApplyPresetInternal(ELakesideTimePreset Preset, bool bBroadcast);
	void ApplyPostProcess(UWorld* World, ELakesideTimePreset Preset);

	UPROPERTY(Transient)
	ELakesideTimePreset CurrentPreset = ELakesideTimePreset::Day;

	float BrightnessOffsetEV = 0.0f;
	float ContrastScale = 1.04f;
};
