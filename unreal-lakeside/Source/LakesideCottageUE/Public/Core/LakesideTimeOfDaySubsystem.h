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

/**
 * Manages Day / Dusk / BlueHour lighting presets without AEM_MANUAL exposure locks.
 * Drives Sun_Main, SkyLight_Main, Fog_Main, and labelled warm accent lights.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideTimeOfDaySubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintCallable, Category = "Lakeside|TimeOfDay")
	void ApplyPreset(ELakesideTimePreset Preset);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|TimeOfDay")
	void CyclePreset();

	UFUNCTION(BlueprintPure, Category = "Lakeside|TimeOfDay")
	ELakesideTimePreset GetCurrentPreset() const { return CurrentPreset; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|TimeOfDay")
	static FText GetPresetDisplayName(ELakesideTimePreset Preset);

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|TimeOfDay")
	FOnLakesideTimePresetChanged OnTimePresetChanged;

private:
	void ApplyPresetInternal(ELakesideTimePreset Preset, bool bBroadcast);

	UPROPERTY(Transient)
	ELakesideTimePreset CurrentPreset = ELakesideTimePreset::Day;
};
