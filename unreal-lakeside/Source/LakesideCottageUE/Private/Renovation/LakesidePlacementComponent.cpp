#include "Renovation/LakesidePlacementComponent.h"
#include "Camera/CameraComponent.h"
#include "CollisionQueryParams.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/OverlapResult.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideDirtActor.h"
#include "Renovation/LakesidePlacedFurnitureActor.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ULakesidePlacementComponent::ULakesidePlacementComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = false;
}

void ULakesidePlacementComponent::BeginPlay()
{
	Super::BeginPlay();
	OwnerCharacter = Cast<ALakesideCharacter>(GetOwner());
}

void ULakesidePlacementComponent::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	DestroyPreviewActor();
	Super::EndPlay(EndPlayReason);
}

void ULakesidePlacementComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (!bIsActive)
	{
		SetComponentTickEnabled(false);
		return;
	}
	UpdatePreviewTransform();
}

void ULakesidePlacementComponent::SetPlacementActive(bool bActive)
{
	if (bIsActive == bActive)
	{
		return;
	}
	bIsActive = bActive;
	if (bIsActive)
	{
		EnsurePreviewActor();
		RefreshPreviewMesh();
		SetComponentTickEnabled(true);
		UpdatePreviewTransform();
	}
	else
	{
		DestroyPreviewActor();
		SetComponentTickEnabled(false);
	}
}

void ULakesidePlacementComponent::CycleItem(int32 Direction)
{
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (!Sub || Sub->GetFurnitureCatalog().Num() == 0)
	{
		return;
	}
	const int32 Num = Sub->GetFurnitureCatalog().Num();
	SelectedIndex = (SelectedIndex + Direction + Num) % Num;
	if (bIsActive)
	{
		RefreshPreviewMesh();
	}
	Sub->EmitToast(FText::Format(FText::FromString(TEXT("已选 {0}")), Sub->GetFurnitureCatalog()[SelectedIndex].DisplayName), 2.0f);
}

void ULakesidePlacementComponent::RotatePreview(float DeltaYawDegrees)
{
	PreviewYaw = FMath::Fmod(PreviewYaw + DeltaYawDegrees + 360.0f, 360.0f);
}

FLakesideFurnitureItem ULakesidePlacementComponent::GetCurrentItem() const
{
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (Sub && Sub->GetFurnitureCatalog().IsValidIndex(SelectedIndex))
	{
		return Sub->GetFurnitureCatalog()[SelectedIndex];
	}
	return FLakesideFurnitureItem();
}

void ULakesidePlacementComponent::EnsurePreviewActor()
{
	if (PreviewActor)
	{
		return;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	PreviewActor = World->SpawnActor<AActor>(AActor::StaticClass(), FVector::ZeroVector, FRotator::ZeroRotator, Params);
	if (!PreviewActor)
	{
		return;
	}

	PreviewMeshComp = NewObject<UStaticMeshComponent>(PreviewActor, TEXT("PlacementPreviewMesh"));
	PreviewActor->SetRootComponent(PreviewMeshComp);
	PreviewMeshComp->SetMobility(EComponentMobility::Movable);
	PreviewMeshComp->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	PreviewMeshComp->SetCastShadow(false);
	PreviewMeshComp->RegisterComponent();

	if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadPreviewMaterial())
	{
		PreviewMID = UMaterialInstanceDynamic::Create(BaseMat, PreviewActor);
	}
}

void ULakesidePlacementComponent::DestroyPreviewActor()
{
	if (PreviewActor)
	{
		PreviewActor->Destroy();
		PreviewActor = nullptr;
		PreviewMeshComp = nullptr;
		PreviewMID = nullptr;
	}
}

void ULakesidePlacementComponent::RefreshPreviewMesh()
{
	if (!PreviewMeshComp)
	{
		return;
	}
	const FLakesideFurnitureItem Item = GetCurrentItem();
	UStaticMesh* Mesh = !Item.MeshPath.IsEmpty() ? LoadObject<UStaticMesh>(nullptr, *Item.MeshPath) : nullptr;
	if (!Mesh)
	{
		Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
	if (Mesh)
	{
		PreviewMeshComp->SetStaticMesh(Mesh);
		const FVector UseScale = Mesh->GetName().Contains(TEXT("Cube"))
			? FVector(Item.CollisionExtent.X * 2.0f / 100.0f, Item.CollisionExtent.Y * 2.0f / 100.0f, Item.CollisionExtent.Z * 2.0f / 100.0f)
			: Item.Scale;
		PreviewMeshComp->SetWorldScale3D(UseScale);

		if (PreviewMID)
		{
			for (int32 i = 0; i < PreviewMeshComp->GetNumMaterials(); ++i)
			{
				PreviewMeshComp->SetMaterial(i, PreviewMID);
			}
		}
	}
}

void ULakesidePlacementComponent::UpdatePreviewTransform()
{
	if (!IsValid(OwnerCharacter) || !PreviewActor || !PreviewMeshComp)
	{
		return;
	}
	UCameraComponent* Cam = OwnerCharacter->GetFirstPersonCamera();
	UWorld* World = GetWorld();
	if (!Cam || !World)
	{
		return;
	}

	const FVector Start = Cam->GetComponentLocation();
	const FVector End = Start + Cam->GetForwardVector() * PlacementReach;

	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesidePlacement), false, OwnerCharacter);
	Params.AddIgnoredActor(PreviewActor);
	const bool bHit = World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params);

	if (!bHit)
	{
		bHasValidSurface = false;
		bCurrentPlacementValid = false;
		PreviewActor->SetActorHiddenInGame(true);
		return;
	}

	bHasValidSurface = Hit.ImpactNormal.Z > 0.85f;
	FVector Snapped = Hit.ImpactPoint;
	if (GridSnapSize > 1.0f)
	{
		Snapped.X = FMath::GridSnap(Snapped.X, GridSnapSize);
		Snapped.Y = FMath::GridSnap(Snapped.Y, GridSnapSize);
	}
	CurrentPlaceLocation = Snapped;

	const FLakesideFurnitureItem Item = GetCurrentItem();
	const FRotator Rot(0.0f, PreviewYaw, 0.0f);
	float MinZOffset = 0.0f;
	if (UStaticMesh* Mesh = PreviewMeshComp->GetStaticMesh())
	{
		MinZOffset = -Mesh->GetBoundingBox().Min.Z * PreviewMeshComp->GetComponentScale().Z;
	}
	PreviewActor->SetActorHiddenInGame(false);
	PreviewActor->SetActorLocationAndRotation(Snapped + FVector(0.0f, 0.0f, MinZOffset), Rot);

	// Overlap validity check (shrink extent slightly so flush floor resting is allowed)
	bool bBlocked = !bHasValidSurface;
	if (!bBlocked)
	{
		FVector CheckExt = Item.CollisionExtent;
		CheckExt.Z = FMath::Max(12.0f, CheckExt.Z - 4.0f);
		const FVector CheckCenter = Snapped + FVector(0.0f, 0.0f, CheckExt.Z + 6.0f);
		TArray<FOverlapResult> Overlaps;
		FCollisionObjectQueryParams ObjParams;
		ObjParams.AddObjectTypesToQuery(ECC_WorldStatic);
		ObjParams.AddObjectTypesToQuery(ECC_WorldDynamic);
		ObjParams.AddObjectTypesToQuery(ECC_Pawn);
		FCollisionQueryParams OverParams(SCENE_QUERY_STAT(LakesidePlacementOverlap), false, OwnerCharacter);
		OverParams.AddIgnoredActor(PreviewActor);
		if (World->OverlapMultiByObjectType(Overlaps, CheckCenter, Rot.Quaternion(), ObjParams, FCollisionShape::MakeBox(CheckExt), OverParams))
		{
			for (const FOverlapResult& Res : Overlaps)
			{
				if (AActor* OverActor = Res.GetActor())
				{
					if (OverActor->IsA<ALakesideDirtActor>())
					{
						continue;
					}
					const FString Label = OverActor->GetActorNameOrLabel();
					if (Label.Contains(TEXT("Floor")) || Label.Contains(TEXT("Deck")) || Label.Contains(TEXT("Terrain")) || Label.Contains(TEXT("Plinth")) || Label.Contains(TEXT("Step")))
					{
						continue;
					}
					bBlocked = true;
					break;
				}
			}
		}
	}

	bCurrentPlacementValid = !bBlocked;
	if (PreviewMID)
	{
		const FLinearColor ValidCol(0.18f, 0.82f, 0.42f, 1.0f);
		const FLinearColor InvalidCol(0.88f, 0.24f, 0.22f, 1.0f);
		PreviewMID->SetVectorParameterValue(TEXT("Color"), bCurrentPlacementValid ? ValidCol : InvalidCol);
	}
}

bool ULakesidePlacementComponent::TryPlaceCurrentItem()
{
	if (!bIsActive || !bCurrentPlacementValid)
	{
		return false;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return false;
	}

	const FLakesideFurnitureItem Item = GetCurrentItem();
	UStaticMesh* Mesh = !Item.MeshPath.IsEmpty() ? LoadObject<UStaticMesh>(nullptr, *Item.MeshPath) : nullptr;
	if (!Mesh)
	{
		Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
	const FVector UseScale = (Mesh && Mesh->GetName().Contains(TEXT("Cube")))
		? FVector(Item.CollisionExtent.X * 2.0f / 100.0f, Item.CollisionExtent.Y * 2.0f / 100.0f, Item.CollisionExtent.Z * 2.0f / 100.0f)
		: Item.Scale;

	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	ALakesidePlacedFurnitureActor* Placed = World->SpawnActor<ALakesidePlacedFurnitureActor>(
		ALakesidePlacedFurnitureActor::StaticClass(),
		CurrentPlaceLocation,
		FRotator(0.0f, PreviewYaw, 0.0f),
		Params);
	if (!Placed)
	{
		return false;
	}
	Placed->InitializeFurniture(Item.Id, Item.DisplayName, Item.Price, Mesh, UseScale, Item.Tint);
	UndoStack.Add(Placed);

	if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
	{
		Sub->SpawnBurstParticles(CurrentPlaceLocation + FVector(0.0f, 0.0f, 8.0f), FVector::UpVector, FLinearColor(0.86f, 0.78f, 0.62f, 1.0f), 6, 125.0f, 2.2f);
		Sub->NotifyFurniturePlaced(GetPlacedCount());
		Sub->EmitToast(FText::Format(FText::FromString(TEXT("已放置{0}  Z 撤销")), Item.DisplayName), 2.4f);
	}
	return true;
}

bool ULakesidePlacementComponent::UndoLastPlacement()
{
	PruneInvalidPlaced();
	if (UndoStack.Num() == 0)
	{
		return false;
	}
	ALakesidePlacedFurnitureActor* Target = UndoStack.Pop().Get();
	if (!IsValid(Target))
	{
		return false;
	}
	const FText Name = Target->GetDisplayName();
	const int32 Price = Target->GetPaidPrice();
	Target->Destroy();

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->NotifyFurniturePlaced(GetPlacedCount());
			Sub->NotifyFurnitureRefunded(Name, Price);
		}
	}
	return true;
}

bool ULakesidePlacementComponent::RemoveFurniture(ALakesidePlacedFurnitureActor* Target)
{
	if (!IsValid(Target))
	{
		return false;
	}
	const FText Name = Target->GetDisplayName();
	const int32 Price = Target->GetPaidPrice();
	UndoStack.RemoveAll([Target](const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Target;
	});
	Target->Destroy();

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->NotifyFurniturePlaced(GetPlacedCount());
			Sub->NotifyFurnitureRefunded(Name, Price);
		}
	}
	return true;
}

int32 ULakesidePlacementComponent::GetPlacedCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr : UndoStack)
	{
		if (Ptr.IsValid())
		{
			Count++;
		}
	}
	return Count;
}

void ULakesidePlacementComponent::PruneInvalidPlaced()
{
	UndoStack.RemoveAll([](const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr)
	{
		return !Ptr.IsValid();
	});
}
