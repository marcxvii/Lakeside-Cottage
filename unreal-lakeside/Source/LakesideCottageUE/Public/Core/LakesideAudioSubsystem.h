#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Player/LakesideFootstepTypes.h"
#include "Containers/Ticker.h"
#include "LakesideAudioSubsystem.generated.h"

class ALakesideDoorActor;
class UAudioComponent;
class UPointLightComponent;
class USoundBase;

/**
 * M5 Natural acoustics: CC0 ambient beds, spatial creek/lake/fireplace loops,
 * door-aware indoor low-pass occlusion, material footsteps, tool Foley and UI cues.
 *
 * All exterior loops share ONE occlusion curve (see UpdateAmbientMix): every
 * component in OccludedLoops gets the same low-pass frequency per update, so
 * spatial beds (surf, creek) muffle exactly like the 2D wind bed indoors.
 * The fireplace loop is the only non-occluded bed; it follows the hearth
 * light switch instead. Crickets are gated by the time-of-day preset.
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
	// PlayFootstep returns false when no sound played so callers can fall back to legacy sounds.
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") bool PlayFootstep(ELakesideFootstepSurface Surface, bool bSprint = false);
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

	// QA only: -1 = automatic (pawn position), 0..1 = forced indoor weight for headless checks.
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Audio") void SetForcedIndoorWeight(float Weight) { ForcedIndoorWeight = FMath::Clamp(Weight, -1.0f, 1.0f); }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Audio") float GetForcedIndoorWeight() const { return ForcedIndoorWeight; }

private:
	// Cached sound lookup: each asset is loaded at most once; misses are remembered
	// so a missing asset warns once instead of grinding LoadObject on every call.
	USoundBase* LoadSound(const FString& ShortName);
	USoundBase* PickRandomSound(const TArray<TObjectPtr<USoundBase>>& Arr) const;
	void EnsureFootstepArray(TArray<TObjectPtr<USoundBase>>& Out, const TCHAR* Prefix);
	void EnsureHammerSounds();
	void EnsurePlankSounds();
	bool IsFireplaceLit() const;
	static float ReadLowPassHz(const UAudioComponent* Comp);

	UAudioComponent* SpawnLoop2D(USoundBase* Sound, float Volume, bool bSpatialize, FVector Location, float FalloffCm);
	UAudioComponent* PlayOneShot2D(USoundBase* Sound, float Volume, float Pitch = 1.0f);
	UAudioComponent* PlayOneShotAt(USoundBase* Sound, FVector Location, float Volume, float FalloffCm = 1800.0f, float Pitch = 1.0f);

	void ConfigureSpatial(UAudioComponent* Comp, bool bSpatialize, float FalloffCm);
	void RefreshAnchors();
	void UpdateOcclusion(float DeltaTime);
	void UpdateAmbientMix(float DeltaTime);
	void UpdateRandomOneShots(float DeltaTime);
	bool DiagTicker(float DeltaTime);

	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> AmbientLoops;

	/** Every exterior bed (wind, surf points, creeks, crickets): one shared low-pass curve. */
	UPROPERTY(Transient)
	TArray<TObjectPtr<UAudioComponent>> OccludedLoops;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> WindLoop;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> FireplaceLoop;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> CreekLoop;

	UPROPERTY(Transient)
	TObjectPtr<UAudioComponent> CricketLoop;

	UPROPERTY(Transient)
	TMap<FString, TObjectPtr<USoundBase>> SoundCache;
	TSet<FString> SoundMissNames;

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
	FString ExteriorDoorMatchSource = TEXT("none");

	UPROPERTY(Transient)
	TWeakObjectPtr<UPointLightComponent> FireplaceLightComp;

	FVector FireplaceLocation = FVector(-185.0, -520.0, 95.0);

	float CurrentIndoorWeight = 0.0f;
	float CurrentAmbientCutoffHz = 18000.0f;
	float CachedDoorOpenFraction = 0.0f;
	float BirdTimerSec = 8.0f;
	float CreakTimerSec = 32.0f;
	float ScrubCooldown = 0.0f;
	float PaintCooldown = 0.0f;
	float AmbientMixTimer = 0.0f;
	float InitRetryTimerSec = 0.0f;
	float DoorRefreshTimerSec = 0.0f;
	float CricketVolCurrent = 0.0f;
	float ForcedIndoorWeight = -1.0f;
	int32 InitAttemptCount = 0;
	int32 FootstepCounter = 0;
	int32 PlayedOneShotCount = 0;
	bool bCachedIndoors = false;
	bool bAudioInitialized = false;

	// -LakesideDiag headless sequence state (inert unless the command-line flag is present)
	float DiagElapsedSec = 0.0f;
	int32 DiagStage = 0;
	FTSTicker::FDelegateHandle DiagTickerHandle;
};
