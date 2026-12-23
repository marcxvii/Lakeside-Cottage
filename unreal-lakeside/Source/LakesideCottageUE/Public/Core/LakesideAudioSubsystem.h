#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Player/LakesideCharacter.h"
#include "LakesideAudioSubsystem.generated.h"

class ALakesideDoorActor;
class UAudioComponent;
class USoundBase;

/**
 * M5 Natural acoustics: CC0 ambient beds, spatial creek/lake/fireplace loops,
 * door-aware indoor low-pass occlusion, material footsteps, tool Foley and UI cues.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideAudioSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;
	virtual void Tick(float DeltaTime) override;
	virtual TStatId GetStatId() const override { RETURN_QUICK_DECLARE_CYCLE_STAT(ULakesideAudioSubsystem, STATGROUP_Tickables); }
	virtual ETickableTickType GetTickableTickType() const override { return ETickableTickType::Conditional; }
	virtual bool IsTickable() const override;

	// One-shot / continuous feedback (safe to call from C++ or Blueprints; never crashes if audio device is absent)
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayFootstep(ELakesideFootstepSurface Surface, bool bSprint = false);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayHammerHit(int32 HitNumber, bool bCompleted, FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayScrubTick(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayPaintTick(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayDoorSound(bool bIsOpening, FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayLightSwitch(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayTrashGrab(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayTrashThrow(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayTrashBinDeposit(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayCarryPickup(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayCarryDrop(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayCarryInstall(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayFurniturePlace(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayFurnitureRefund();
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayPayoutCoins(FVector Location);
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayCommissionAccept();
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void PlayDeviceToggle(bool bIsOpen);

	// QA / diagnostic state (also Blueprint-readable for HUD debugging)
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") bool IsPlayerIndoors() const { return bCachedIndoors; }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") float GetDoorOpenFraction() const { return CachedDoorOpenFraction; }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") float GetAmbientLowPassHz() const { return CurrentAmbientCutoffHz; }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") float GetAmbientIndoorWeight() const { return CurrentIndoorWeight; }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") int32 GetActiveAmbientLoopCount() const;
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") FVector GetFireplaceLocation() const { return FireplaceLocation; }
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") FString RunAcousticDiagnostics();

private:
	USoundBase* LoadSound(const FString& ShortName) const;
	USoundBase* PickRandomSound(const TArray<TObjectPtr<USoundBase>>& Arr) const;

	UAudioComponent* SpawnLoop2D(USoundBase* Sound, float Volume, bool bSpatialize, FVector Location, float FalloffCm, bool bAttachToWorld = true);
	UAudioComponent* PlayOneShot2D(USoundBase* Sound, float Volume, float Pitch = 1.0f);
	UAudioComponent* PlayOneShotAt(USoundBase* Sound, FVector Location, float Volume, float FalloffCm = 1800.0f, float Pitch = 1.0f);

	void ConfigureSpatial(UAudioComponent* Comp, bool bSpatialize, float FalloffCm);
	void RefreshDoors();
	void UpdateOcclusion(float DeltaTime);
	void UpdateAmbientMix(float DeltaTime);
	void UpdateRandomOneShots(float DeltaTime);

	UFUNCTION() void HandleDoorChanged(bool bIsOpen);

	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> AmbientLoops;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> WindLoops;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> SurfLoops;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> OutdoorSpatialLoops;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> FireplaceLoop;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> CreekLoop;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> CricketLoop;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> BirdSounds;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> CreakSounds;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> FootstepGrass;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> FootstepWood;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> FootstepStone;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> FootstepWater;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> HammerSounds;

	UPROPERTY(Transient)
	TArray<TObjectPtr<USoundBase>> PlankSounds;

	UPROPERTY(Transient)
	TArray<TWeakObjectPtr<ALakesideDoorActor>> TrackedDoors;

	/** Exterior doors only (Door_Front, Door_Back); interior room doors do not affect indoor sealing. */
	TArray<TWeakObjectPtr<ALakesideDoorActor>> ExteriorDoors;

	FVector FireplaceLocation = FVector(-185.0, -520.0, 95.0);

	float CurrentIndoorWeight = 0.0f;
	float CurrentAmbientCutoffHz = 18000.0f;
	float CachedDoorOpenFraction = 0.0f;
	float BirdTimerSec = 8.0f;
	float CreakTimerSec = 32.0f;
	float ScrubCooldown = 0.0f;
	float PaintCooldown = 0.0f;
	float AmbientMixTimer = 0.0f;
	int32 FootstepCounter = 0;
	int32 PlayedOneShotCount = 0;
	bool bCachedIndoors = false;
	bool bAudioInitialized = false;
};
