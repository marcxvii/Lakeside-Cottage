#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Containers/Ticker.h"
#include "LakesideAmbienceSubsystem.generated.h"

class UInstancedStaticMeshComponent;
class UMaterialInterface;
class UMaterialInstanceDynamic;
class UPointLightComponent;

/**
 * M5 Micro-motion atmosphere: chimney smoke puffs, sunlit interior dust motes,
 * dusk/blue-hour fireflies along the trail and hearth, hearth flame tongues, and gentle firelight flicker.
 * Lightweight pooled UInstancedStaticMeshComponent instances (no per-frame actor spawning).
 * Hearth flames follow the fireplace light switch; smoke dims after sunset.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideAmbienceSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Tick(float DeltaTime) override;
	virtual TStatId GetStatId() const override { RETURN_QUICK_DECLARE_CYCLE_STAT(ULakesideAmbienceSubsystem, STATGROUP_Tickables); }
	virtual ETickableTickType GetTickableTickType() const override { return ETickableTickType::Conditional; }
	virtual bool IsTickable() const override;
	virtual void Deinitialize() override;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Ambience") int32 GetActivePuffCount() const;
	UFUNCTION(BlueprintPure, Category = "Lakeside|Ambience") int32 GetFireflyCount() const { return FireflyCount; }
	UFUNCTION(BlueprintPure, Category = "Lakeside|Ambience") bool IsAmbienceReady() const { return bReady; }
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Ambience") void RefreshTimeOfDayAccent();
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Ambience") FString RunAmbienceDiagnostics();

private:
	struct FPuffSeed
	{
		FVector Origin;
		float Phase;      // 0..1 life phase offset
		float PeriodSec;  // cycle duration
		float RiseCm;     // vertical travel
		float DriftCm;    // wind drift
		float BaseSize;   // cm diameter
		FLinearColor Color;
		float MaxOpacity;
		float Glow;       // custom data 1 (1.0 = normal lit tint)
	};

	struct FFireflySeed
	{
		FVector Anchor;
		float Phase;
		float Radius;
		float Speed;
	};

	UInstancedStaticMeshComponent* EnsurePuffISM();
	UInstancedStaticMeshComponent* EnsureFireflyISM();
	void BuildSeeds();
	void PushInstancesToISM(UInstancedStaticMeshComponent* ISM, const TArray<FTransform>& Transforms, const TArray<float>& Opacity, const TArray<float>& Glow);
	float ComputeFireflyVisibility() const;
	float ComputeDaylightFactor() const;
	bool IsFireplaceLit() const;
	bool DiagTicker(float DeltaTime);

	UPROPERTY(Transient)
	TObjectPtr<UInstancedStaticMeshComponent> SmokeISM;

	UPROPERTY(Transient)
	TObjectPtr<UInstancedStaticMeshComponent> DustISM;

	UPROPERTY(Transient)
	TObjectPtr<UInstancedStaticMeshComponent> EmberISM;

	UPROPERTY(Transient)
	TObjectPtr<UInstancedStaticMeshComponent> FireflyISM;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInterface> PuffMaterial;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInterface> GlowMaterial;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> SmokeMID;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> DustMID;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> EmberMID;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> FireflyMID;

	UPROPERTY(Transient)
	TWeakObjectPtr<UPointLightComponent> FireplaceLightComp;

	TArray<FPuffSeed> SmokeSeeds;
	TArray<FPuffSeed> DustSeeds;
	TArray<FPuffSeed> EmberSeeds;
	TArray<FFireflySeed> FireflySeeds;

	// Reused per-frame scratch (capacity kept across frames; avoids heap churn in Tick)
	TArray<FTransform> ScratchTransforms;
	TArray<float> ScratchOpacity;
	TArray<float> ScratchGlow;

	float ElapsedSec = 0.0f;
	float FlickerTimer = 0.0f;
	float InitRetryTimerSec = 0.0f;
	int32 InitAttemptCount = 0;
	float CachedFireBaseIntensity = 38.0f;
	FVector CachedCamLoc = FVector::ZeroVector;
	FLinearColor SmokeTintCurrent = FLinearColor(0.80f, 0.79f, 0.78f, 1.0f);
	int32 FireflyCount = 48;
	bool bSeedsBuilt = false;
	bool bReady = false;
	bool bInitializedWorld = false;

	// -LakesideDiag headless sequence state (inert unless the command-line flag is present)
	float DiagElapsedSec = 0.0f;
	int32 DiagStage = 0;
	FTSTicker::FDelegateHandle DiagTickerHandle;
};
