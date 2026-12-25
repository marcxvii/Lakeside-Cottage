#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideRepairSpotActor.generated.h"

class USceneComponent;
class UStaticMeshComponent;

/**
 * Multi-hit repair target (2-3 hammer strikes with escalating snap-back animation, subtle camera kick,
 * and wood-chip particle bursts).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideRepairSpotActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideRepairSpotActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	bool Strike(ALakesideCharacter* Interactor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	bool StrikeAtWorldPoint(ALakesideCharacter* Interactor, const FVector& WorldHitPoint, const FVector& WorldHitNormal);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetRepairedInstant(bool bSilent = false);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetRepairState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsRepaired() const { return bIsRepaired; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetHitsDone() const { return HitsDone; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetMaxHits() const { return MaxHits; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsSinking() const { return bSinking; }

	/** True during the final 0.24s settle: repaired is committed, hiding is deferred. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsSettlingFinal() const { return bSettlingFinal; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool HasCompletionNotified() const { return bCompletionNotified; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	float GetCurrentDamageRatio() const { return CurrentDamageRatio; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FText SpotLabel;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation", meta = (ClampMin = "2", ClampMax = "4"))
	int32 MaxHits = 3;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FVector PlankSize = FVector(0.86f, 0.24f, 0.05f);

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> VisualPivot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> BrokenPlankA;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> BrokenPlankB;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> CrackAccent;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailShaft0;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailShaft1;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailShaft2;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailHead0;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailHead1;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> NailHead2;

private:
	void ApplyDamagePose(float DamageRatio);
	void ApplyRepairedVisibility(bool bRepairedState);
	void FinalizeSettledRepair();
	void NotifyRepairCompletedOnce();

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> PlankMID;

	UPROPERTY(Transient)
	bool bUsingTexturedWood = false;

	int32 HitsDone = 0;
	bool bIsRepaired = false;
	bool bFinalizedHidden = false;
	bool bCompletionNotified = false;
	float CurrentDamageRatio = 1.0f;
	float BounceTimer = 0.0f;
	bool bBouncing = false;
	bool bSinking = false;
	bool bSettlingFinal = false;
	float SinkElapsed = 0.0f;
	float SinkDuration = 0.20f;
	float SinkFrom = 1.0f;
	float SinkTo = 1.0f;
	bool bHasPendingHit = false;
	FVector PendingHitPoint = FVector::ZeroVector;
	FVector PendingHitNormal = FVector::UpVector;
};
