#include "Renovation/LakesideRenovationSubsystem.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "LakesideCottageUE.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Renovation/LakesideCarryItemActor.h"
#include "Renovation/LakesideDirtActor.h"
#include "Renovation/LakesideInstallSlotActor.h"
#include "Renovation/LakesidePaintWallActor.h"
#include "Renovation/LakesideRepairSpotActor.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "EngineUtils.h"
#include "Renovation/LakesideTrashActor.h"
#include "TimerManager.h"

namespace
{
	ULakesideSaveGameSubsystem* GetSaveSubsystem(UWorld* World)
	{
		return World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	}
}

void ULakesideRenovationSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	InitDefaults();
}

void ULakesideRenovationSubsystem::InitDefaults()
{
	PaintSwatches.Empty();
	PaintSwatches.Emplace(FText::FromString(TEXT("暖米白")), FLinearColor(0.58f, 0.52f, 0.42f, 1.0f));
	PaintSwatches.Emplace(FText::FromString(TEXT("雾浅灰")), FLinearColor(0.32f, 0.35f, 0.38f, 1.0f));
	PaintSwatches.Emplace(FText::FromString(TEXT("鼠尾草绿")), FLinearColor(0.11f, 0.24f, 0.14f, 1.0f));
	PaintSwatches.Emplace(FText::FromString(TEXT("湖蓝灰")), FLinearColor(0.09f, 0.19f, 0.28f, 1.0f));
	PaintSwatches.Emplace(FText::FromString(TEXT("原木暖褐")), FLinearColor(0.24f, 0.14f, 0.07f, 1.0f));

	FurnitureCatalog.Empty();
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Stool_Round");
		Item.DisplayName = FText::FromString(TEXT("原木圆凳"));
		Item.Price = 160;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/bar_chair_round_01/bar_chair_round_01_1k/StaticMeshes/bar_chair_round_01_1k.bar_chair_round_01_1k");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(22.0f, 22.0f, 32.0f);
		Item.Tint = FLinearColor(0.78f, 0.64f, 0.46f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Chair_Dining");
		Item.DisplayName = FText::FromString(TEXT("餐椅"));
		Item.Price = 240;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/dining_chair_02/dining_chair_02_1k/StaticMeshes/dining_chair_02_1k.dining_chair_02_1k");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(26.0f, 26.0f, 42.0f);
		Item.Tint = FLinearColor(0.76f, 0.66f, 0.52f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Nightstand");
		Item.DisplayName = FText::FromString(TEXT("胡桃木床头柜"));
		Item.Price = 320;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/ClassicNightstand_01/ClassicNightstand_01_1k/StaticMeshes/ClassicNightstand_01_1k.ClassicNightstand_01_1k");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(26.0f, 24.0f, 30.0f);
		Item.Tint = FLinearColor(0.55f, 0.39f, 0.25f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("CoffeeTable");
		Item.DisplayName = FText::FromString(TEXT("实木茶几"));
		Item.Price = 480;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/modern_coffee_table_01/modern_coffee_table_01_1k/StaticMeshes/modern_coffee_table_01_1k.modern_coffee_table_01_1k");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(52.0f, 34.0f, 22.0f);
		Item.Tint = FLinearColor(0.68f, 0.54f, 0.38f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("LoungeChair");
		Item.DisplayName = FText::FromString(TEXT("观景单人椅"));
		Item.Price = 680;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/mid_century_lounge_chair/mid_century_lounge_chair_1k/StaticMeshes/mid_century_lounge_chair_1k.mid_century_lounge_chair_1k");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(38.0f, 38.0f, 38.0f);
		Item.Tint = FLinearColor(0.72f, 0.45f, 0.26f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	// Wave 1 garden and lounge pieces from the verified CC0Import set.
	// Scales come from each mesh's real bounding box (headless probe):
	// sofa 273x93x112 at 0.8 -> 218x74x90; moss rock 224x337x147 at 0.45;
	// stump 143x159x57 at 0.8; boulder 127x183x100 at 0.9; log 305x28x29 at 1.25.
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("StumpStool");
		Item.DisplayName = FText::FromString(TEXT("原木树桩凳"));
		Item.Price = 380;
		Item.MeshPath = TEXT("/Game/CC0Import/models/tree_stump/StaticMeshes/tree_stump.tree_stump");
		Item.Scale = FVector(0.8f, 0.8f, 0.8f);
		Item.CollisionExtent = FVector(57.0f, 64.0f, 23.0f);
		Item.Tint = FLinearColor(0.62f, 0.47f, 0.32f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("MossRockGarden");
		Item.DisplayName = FText::FromString(TEXT("苔石小景"));
		Item.Price = 420;
		Item.MeshPath = TEXT("/Game/CC0Import/models/moss_rocks/StaticMeshes/rock_moss_set_01_rock01.rock_moss_set_01_rock01");
		Item.Scale = FVector(0.45f, 0.45f, 0.45f);
		Item.CollisionExtent = FVector(50.0f, 76.0f, 33.0f);
		Item.Tint = FLinearColor(0.55f, 0.58f, 0.46f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("GardenBoulder");
		Item.DisplayName = FText::FromString(TEXT("湖畔景石"));
		Item.Price = 460;
		Item.MeshPath = TEXT("/Game/CC0Import/models/boulder_rock_1/StaticMeshes/boulder_rock_1.boulder_rock_1");
		Item.Scale = FVector(0.9f, 0.9f, 0.9f);
		Item.CollisionExtent = FVector(57.0f, 83.0f, 45.0f);
		Item.Tint = FLinearColor(0.62f, 0.63f, 0.60f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("LogBench");
		Item.DisplayName = FText::FromString(TEXT("原木长凳"));
		Item.Price = 480;
		Item.MeshPath = TEXT("/Game/CC0Import/models/fallen_log/StaticMeshes/fallen_log.fallen_log");
		Item.Scale = FVector(1.25f, 1.25f, 1.25f);
		Item.CollisionExtent = FVector(191.0f, 18.0f, 18.0f);
		Item.Tint = FLinearColor(0.58f, 0.44f, 0.30f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Sofa_ThreeSeat");
		Item.DisplayName = FText::FromString(TEXT("三人布艺沙发"));
		Item.Price = 1380;
		Item.MeshPath = TEXT("/Game/CC0Import/furniture/sofa_03/sofa_03_1k/StaticMeshes/sofa_03_1k.sofa_03_1k");
		Item.Scale = FVector(0.8f, 0.8f, 0.8f);
		Item.CollisionExtent = FVector(109.0f, 37.0f, 45.0f);
		Item.Tint = FLinearColor(0.82f, 0.78f, 0.68f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	// Wave 3 pieces from Modular_Rural_Cabin and the Fab corner desk.
	// Scales come from each mesh's real bounding box (headless probe,
	// sizes in cm): rocking chair 74x104x143; picnic table 155x163x80;
	// small wooden table 71x115x85; log pile 72x223x82; corner desk
	// 120x100x79. CollisionExtent is the scaled half size of each box.
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("RockingChair");
		Item.DisplayName = FText::FromString(TEXT("原木摇椅"));
		Item.Price = 520;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Rocking_Chair.Rocking_Chair");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(36.8f, 52.1f, 71.5f);
		Item.Tint = FLinearColor(0.62f, 0.47f, 0.32f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("PicnicTable");
		Item.DisplayName = FText::FromString(TEXT("露台长木桌"));
		Item.Price = 780;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Picnic_Table.Picnic_Table");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(77.4f, 81.4f, 40.0f);
		Item.Tint = FLinearColor(0.66f, 0.52f, 0.36f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("SideTable_Small");
		Item.DisplayName = FText::FromString(TEXT("原木边几"));
		Item.Price = 340;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Wooden_Table_Small.Wooden_Table_Small");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(35.4f, 57.4f, 42.3f);
		Item.Tint = FLinearColor(0.68f, 0.54f, 0.38f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Fireplace_LogPile");
		Item.DisplayName = FText::FromString(TEXT("壁炉木柴架"));
		Item.Price = 260;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Log_Pile_2.Log_Pile_2");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(36.0f, 111.4f, 40.8f);
		Item.Tint = FLinearColor(0.56f, 0.42f, 0.28f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("CornerDesk_Study");
		Item.DisplayName = FText::FromString(TEXT("书房转角桌"));
		Item.Price = 880;
		Item.MeshPath = TEXT("/Game/Fab/L-Shaped_Corner_Desk/lcornerdesk/StaticMeshes/lcornerdesk.lcornerdesk");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(60.0f, 50.0f, 39.5f);
		Item.Tint = FLinearColor(0.60f, 0.50f, 0.38f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	// Wave 4 pieces from Modular_Rural_Cabin props and CC0Import rocks.
	// Scales come from each mesh's real bounding box (headless probe,
	// sizes in cm): old sofa 273x112x112 at 0.8; old fridge 75x79x186 at
	// 0.9; barbecue 59x66x93 at 1.0; wooden crate 90x90x75 at 1.0; small
	// boulder 17x32x14 at 2.5. CollisionExtent is the scaled half size.
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("Sofa_Old");
		Item.DisplayName = FText::FromString(TEXT("磨旧沙发"));
		Item.Price = 960;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Old_Sofa.Old_Sofa");
		Item.Scale = FVector(0.8f, 0.8f, 0.8f);
		Item.CollisionExtent = FVector(109.2f, 44.7f, 44.8f);
		Item.Tint = FLinearColor(0.70f, 0.62f, 0.50f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("VintageFridge");
		Item.DisplayName = FText::FromString(TEXT("老式冰箱"));
		Item.Price = 820;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Refrigerator_Old.Refrigerator_Old");
		Item.Scale = FVector(0.9f, 0.9f, 0.9f);
		Item.CollisionExtent = FVector(33.5f, 35.5f, 83.7f);
		Item.Tint = FLinearColor(0.78f, 0.80f, 0.76f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("GardenGrill");
		Item.DisplayName = FText::FromString(TEXT("庭院烤架"));
		Item.Price = 560;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Barbecue.Barbecue");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(29.3f, 32.8f, 46.7f);
		Item.Tint = FLinearColor(0.42f, 0.40f, 0.38f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("WoodenCrate");
		Item.DisplayName = FText::FromString(TEXT("木板箱"));
		Item.Price = 220;
		Item.MeshPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Wooden_Crate.Wooden_Crate");
		Item.Scale = FVector(1.0f, 1.0f, 1.0f);
		Item.CollisionExtent = FVector(45.2f, 45.2f, 37.7f);
		Item.Tint = FLinearColor(0.64f, 0.50f, 0.34f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
	{
		FLakesideFurnitureItem Item;
		Item.Id = TEXT("GardenStone_Small");
		Item.DisplayName = FText::FromString(TEXT("小景石"));
		Item.Price = 240;
		Item.MeshPath = TEXT("/Game/CC0Import/models/boulder_rock_2/StaticMeshes/boulder_rock_2.boulder_rock_2");
		Item.Scale = FVector(2.5f, 2.5f, 2.5f);
		Item.CollisionExtent = FVector(21.1f, 40.0f, 18.0f);
		Item.Tint = FLinearColor(0.62f, 0.63f, 0.58f, 1.0f);
		FurnitureCatalog.Add(Item);
	}
}

void ULakesideRenovationSubsystem::RegisterTrash(ALakesideTrashActor* Actor)
{
	if (IsValid(Actor))
	{
		TrashActors.AddUnique(Actor);
		ApplySavedProgressTo(Actor);
		RefreshAndBroadcastStats();
	}
}

void ULakesideRenovationSubsystem::UnregisterTrash(ALakesideTrashActor* Actor)
{
	TrashActors.RemoveAll([Actor](const TWeakObjectPtr<ALakesideTrashActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Actor;
	});
	RefreshAndBroadcastStats();
}

void ULakesideRenovationSubsystem::NotifyTrashCleared(ALakesideTrashActor* Actor)
{
	RefreshAndBroadcastStats();
	PersistCompletedTargets();
	EmitToast(FText::FromString(TEXT("垃圾已入筐")), 2.2f);
}

void ULakesideRenovationSubsystem::RegisterDirt(ALakesideDirtActor* Actor)
{
	if (IsValid(Actor))
	{
		DirtActors.AddUnique(Actor);
		ApplySavedProgressTo(Actor);
		RefreshAndBroadcastStats();
	}
}

void ULakesideRenovationSubsystem::UnregisterDirt(ALakesideDirtActor* Actor)
{
	DirtActors.RemoveAll([Actor](const TWeakObjectPtr<ALakesideDirtActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Actor;
	});
	RefreshAndBroadcastStats();
}

void ULakesideRenovationSubsystem::NotifyDirtCleaned(ALakesideDirtActor* Actor)
{
	RefreshAndBroadcastStats();
	CheckDirtMilestones();
	PersistCompletedTargets();
}

void ULakesideRenovationSubsystem::CheckDirtMilestones()
{
	int32 Total = 0;
	int32 Cleaned = 0;
	TArray<ALakesideDirtActor*> Remaining;

	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Dirt = Ptr.Get())
		{
			// Wave 3 and Wave 4 dirt must never feed the first job chain
			// clear or hints.
			if (Dirt->ActorHasTag(TEXT("M3_Dirt_LakeHouse2")) || Dirt->ActorHasTag(TEXT("M3_Dirt_WestStudio")))
			{
				continue;
			}
			Total++;
			if (Dirt->IsCleaned())
			{
				Cleaned++;
			}
			else
			{
				Remaining.Add(Dirt);
			}
		}
	}

	if (Total <= 0)
	{
		return;
	}

	const float Ratio = static_cast<float>(Cleaned) / static_cast<float>(Total);
	if (!bDirtChainClearTriggered && Remaining.Num() > 0 && Ratio >= DirtAutoClearThreshold)
	{
		bDirtChainClearTriggered = true;
		for (ALakesideDirtActor* Dirt : Remaining)
		{
			Dirt->SetCleanedInstant(true);
		}
		RefreshAndBroadcastStats();
		EmitToast(FText::FromString(TEXT("污渍已全部清净")), 3.2f);
		return;
	}

	if (Remaining.Num() == 0)
	{
		for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
		{
			if (ALakesideDirtActor* Dirt = Ptr.Get())
			{
				Dirt->SetHintActive(false);
			}
		}
		if (!bDirtChainClearTriggered)
		{
			bDirtChainClearTriggered = true;
			EmitToast(FText::FromString(TEXT("污渍已全部清净")), 3.2f);
		}
		return;
	}

	if (Remaining.Num() <= DirtHintRemainingThreshold)
	{
		for (ALakesideDirtActor* Dirt : Remaining)
		{
			Dirt->SetHintActive(true);
		}
		if (!bDirtHintTriggered)
		{
			bDirtHintTriggered = true;
			EmitToast(FText::FromString(TEXT("还剩几处污渍，留意地面微光")), 3.0f);
		}
	}
}

void ULakesideRenovationSubsystem::RegisterRepairSpot(ALakesideRepairSpotActor* Actor)
{
	if (IsValid(Actor))
	{
		RepairActors.AddUnique(Actor);
		ApplySavedProgressTo(Actor);
		RefreshAndBroadcastStats();
	}
}

void ULakesideRenovationSubsystem::UnregisterRepairSpot(ALakesideRepairSpotActor* Actor)
{
	RepairActors.RemoveAll([Actor](const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Actor;
	});
	RefreshAndBroadcastStats();
}

void ULakesideRenovationSubsystem::NotifyRepairCompleted(ALakesideRepairSpotActor* Actor)
{
	RefreshAndBroadcastStats();
	PersistCompletedTargets();
	EmitToast(FText::FromString(TEXT("损坏处已修好")), 2.6f);
}

void ULakesideRenovationSubsystem::RegisterPaintWall(ALakesidePaintWallActor* Actor)
{
	if (IsValid(Actor))
	{
		PaintWallActors.AddUnique(Actor);
		ApplySavedProgressTo(Actor);
		RefreshAndBroadcastStats();
	}
}

void ULakesideRenovationSubsystem::UnregisterPaintWall(ALakesidePaintWallActor* Actor)
{
	PaintWallActors.RemoveAll([Actor](const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Actor;
	});
	RefreshAndBroadcastStats();
}

void ULakesideRenovationSubsystem::NotifyWallPainted(ALakesidePaintWallActor* Actor)
{
	RefreshAndBroadcastStats();
	PersistCompletedTargets();
	EmitToast(FText::FromString(TEXT("这面墙已刷匀")), 2.6f);
}

void ULakesideRenovationSubsystem::RegisterCarrySlot(ALakesideInstallSlotActor* Actor)
{
	if (IsValid(Actor))
	{
		CarrySlotActors.AddUnique(Actor);
		ApplySavedProgressTo(Actor);
		RefreshAndBroadcastStats();
	}
}

void ULakesideRenovationSubsystem::UnregisterCarrySlot(ALakesideInstallSlotActor* Actor)
{
	CarrySlotActors.RemoveAll([Actor](const TWeakObjectPtr<ALakesideInstallSlotActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Actor;
	});
	RefreshAndBroadcastStats();
}

void ULakesideRenovationSubsystem::NotifyCarryInstalled(ALakesideInstallSlotActor* Actor)
{
	RefreshAndBroadcastStats();
	PersistCompletedTargets();
	EmitToast(FText::FromString(TEXT("大件已就位")), 2.6f);
}

void ULakesideRenovationSubsystem::NotifyFurniturePlaced(int32 NewPlacedCount)
{
	CachedStats.FurniturePlaced = FMath::Max(0, NewPlacedCount);
	OnStatsChanged.Broadcast(CachedStats);
}

void ULakesideRenovationSubsystem::NotifyFurnitureRefunded(const FText& ItemName, int32 Amount)
{
	OnFurnitureRefunded.Broadcast(ItemName, Amount);
	EmitToast(FText::Format(FText::FromString(TEXT("已收起{0}，退回 ¥{1}")), ItemName, FText::AsNumber(Amount)), 2.8f);
}

void ULakesideRenovationSubsystem::EmitToast(const FText& Message, float DurationSeconds)
{
	OnToast.Broadcast(Message, DurationSeconds);
}

void ULakesideRenovationSubsystem::RefreshAndBroadcastStats()
{
	Errands.Reset();
	int32 SavedFurniture = CachedStats.FurniturePlaced;
	CachedStats = FLakesideRenovationStats();
	CachedStats.FurniturePlaced = SavedFurniture;

	for (const TWeakObjectPtr<ALakesideTrashActor>& Ptr : TrashActors)
	{
		if (ALakesideTrashActor* Actor = Ptr.Get())
		{
			CachedStats.TrashTotal++;
			Errands.Add(FErrand{FString::Printf(TEXT("把%s放进餐桌旁的废料筐"), *Actor->ItemLabel.ToString()), TEXT("对准物品按 E 拾取"), Actor->IsCleared(), false, false});
			if (Actor->IsCleared())
			{
				CachedStats.TrashCleared++;
			}
		}
	}

	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			const bool bIsLakeHouse2 = Actor->ActorHasTag(TEXT("M3_Dirt_LakeHouse2"));
			const bool bIsWestStudio = Actor->ActorHasTag(TEXT("M3_Dirt_WestStudio"));
			Errands.Add(FErrand{bIsWestStudio ? TEXT("擦净西岸画室地面的污渍") : bIsLakeHouse2 ? TEXT("擦净东北湖屋地面的污渍") :
				Actor->ActorHasTag("M2_Dirt_Shed") ? TEXT("擦掉棚屋门口的污渍") :
				Actor->ActorHasTag("M2_Dirt_Entry") ? TEXT("擦净门口的地板") :
				Actor->ActorHasTag("M2_Dirt_Dining") ? TEXT("擦净餐桌和岛台之间的地板") :
				Actor->ActorHasTag("M2_Dirt_Porch") ? TEXT("擦净门廊的泥印") : TEXT("擦净客厅地毯上的污渍"),
				TEXT("按 2 拿拖把，再按住左键"), Actor->IsCleaned(), Actor->ActorHasTag("M2_Dirt_Shed"), false, bIsLakeHouse2, bIsWestStudio});
			// Wave 3 and Wave 4 dirt belong to their own commissions only:
			// they stay out of the M2 totals and home gate the first job
			// bonus reads.
			if (!bIsLakeHouse2 && !bIsWestStudio)
			{
				CachedStats.DirtTotal++;
				if (Actor->IsCleaned())
				{
					CachedStats.DirtCleaned++;
				}
			}
		}
	}

	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			const bool bIsPierLamp = Actor->ActorHasTag(TEXT("M3_Repair_PierLamp"));
			const bool bIsLakeHouse2 = Actor->ActorHasTag(TEXT("M3_Repair_LakeHouse2"));
			const bool bIsWestStudio = Actor->ActorHasTag(TEXT("M3_Repair_WestStudio"));
			Errands.Add(FErrand{bIsWestStudio ? TEXT("修好西岸画室茶炉旁的栏杆") : bIsLakeHouse2 ? TEXT("修好东北湖屋壁炉旁的木板") : bIsPierLamp ? TEXT("钉牢栈桥灯座的木板") :
				Actor->ActorHasTag("M2_Repair_Shed") ? TEXT("钉牢棚屋门口的木板") :
				Actor->ActorHasTag("M2_Repair_Deck") ? TEXT("钉牢门廊的木板") : TEXT("钉牢进门处的木板"),
				TEXT("按 3 拿锤子，点击左键敲打"), Actor->IsRepaired(), Actor->ActorHasTag("M2_Repair_Shed"), bIsPierLamp, bIsLakeHouse2, bIsWestStudio});
			// Pier lamp, LakeHouse2 and WestStudio repairs belong to later
			// commissions only: they stay out of the M2 repair totals the
			// home and shed gates read.
			if (!bIsPierLamp && !bIsLakeHouse2 && !bIsWestStudio)
			{
				CachedStats.RepairsTotal++;
				if (Actor->IsRepaired())
				{
					CachedStats.RepairsDone++;
				}
			}
		}
	}

	for (const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr : PaintWallActors)
	{
		if (ALakesidePaintWallActor* Actor = Ptr.Get())
		{
			CachedStats.WallsTotal++;
			Errands.Add(FErrand{TEXT("给卧室和书房之间的墙刷漆"), TEXT("按 4 拿滚筒，再按住左键"), Actor->IsFullyPainted(), false, false});
			if (Actor->IsFullyPainted())
			{
				CachedStats.WallsPainted++;
			}
		}
	}

	for (const TWeakObjectPtr<ALakesideInstallSlotActor>& Ptr : CarrySlotActors)
	{
		if (ALakesideInstallSlotActor* Actor = Ptr.Get())
		{
			CachedStats.CarryTotal++;
			Errands.Add(FErrand{TEXT("把岛台旁的柴火架搬到壁炉右侧"), TEXT("对准柴火架按 E 搬起"), Actor->IsOccupied(), false, false});
			if (Actor->IsOccupied())
			{
				CachedStats.CarryInstalled++;
			}
		}
	}

	OnStatsChanged.Broadcast(CachedStats);
}

UMaterialInterface* ULakesideRenovationSubsystem::LoadSolidMaterial()
{
	if (UMaterialInterface* Mat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_Solid.M_Reno_Solid")))
	{
		return Mat;
	}
	return LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
}

UMaterialInterface* ULakesideRenovationSubsystem::LoadDirtMaterial()
{
	if (UMaterialInterface* Mat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_Dirt.M_Reno_Dirt")))
	{
		return Mat;
	}
	return LoadSolidMaterial();
}

UMaterialInterface* ULakesideRenovationSubsystem::LoadPreviewMaterial()
{
	if (UMaterialInterface* Mat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_Preview.M_Reno_Preview")))
	{
		return Mat;
	}
	return LoadSolidMaterial();
}

void ULakesideRenovationSubsystem::SpawnBurstParticles(const FVector& Origin, const FVector& Normal, const FLinearColor& Color, int32 Count, float Speed, float ParticleSize, float OriginScatterRadius, float NormalWeight, float RandomWeight)
{
	UWorld* World = GetWorld();
	if (!World || Count <= 0)
	{
		return;
	}

	UStaticMesh* CubeMesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	UMaterialInterface* BaseMat = LoadSolidMaterial();
	if (!CubeMesh || !BaseMat)
	{
		return;
	}

	const FVector SafeNormal = Normal.IsNearlyZero() ? FVector::UpVector : Normal.GetSafeNormal();
	const int32 ClampedCount = FMath::Clamp(Count, 1, 14);
	const float Scatter = FMath::Max(0.0f, OriginScatterRadius);
	const FVector TangentSeed = FMath::Abs(SafeNormal.Z) < 0.9f ? FVector::UpVector : FVector::ForwardVector;
	const FVector Tangent1 = (TangentSeed ^ SafeNormal).GetSafeNormal();
	const FVector Tangent2 = (SafeNormal ^ Tangent1).GetSafeNormal();

	for (int32 i = 0; i < ClampedCount; ++i)
	{
		FVector ChipOrigin = Origin;
		if (Scatter > 0.0f)
		{
			const float Angle = FMath::FRandRange(0.0f, UE_TWO_PI);
			const float Radius = Scatter * FMath::Sqrt(FMath::FRandRange(0.0f, 1.0f));
			ChipOrigin += (Tangent1 * FMath::Cos(Angle) + Tangent2 * FMath::Sin(Angle)) * Radius;
		}
		FActorSpawnParameters Params;
		Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		AStaticMeshActor* Chip = World->SpawnActor<AStaticMeshActor>(AStaticMeshActor::StaticClass(), ChipOrigin, FRotator(FMath::FRandRange(0.0f, 360.0f), FMath::FRandRange(0.0f, 360.0f), 0.0f), Params);
		if (!Chip)
		{
			continue;
		}
		Chip->SetMobility(EComponentMobility::Movable);
		UStaticMeshComponent* MC = Chip->GetStaticMeshComponent();
		MC->SetStaticMesh(CubeMesh);
		MC->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		MC->SetCollisionResponseToAllChannels(ECR_Ignore);
		MC->SetCollisionResponseToChannel(ECC_WorldStatic, ECR_Block);
		MC->SetCastShadow(false);

		const float S = FMath::Max(0.015f, (ParticleSize * FMath::FRandRange(0.65f, 1.35f)) / 100.0f);
		Chip->SetActorScale3D(FVector(S, S * 0.8f, S * 0.5f));

		if (UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, Chip))
		{
			MID->SetVectorParameterValue(TEXT("Color"), Color);
			MC->SetMaterial(0, MID);
		}

		MC->SetSimulatePhysics(true);
		const FVector Dir = (SafeNormal * FMath::Max(0.0f, NormalWeight) + FMath::VRand() * FMath::Max(0.0f, RandomWeight)).GetSafeNormal();
		MC->AddImpulse(Dir * Speed * FMath::FRandRange(0.6f, 1.2f), NAME_None, true);
		Chip->SetLifeSpan(FMath::FRandRange(0.45f, 0.85f));
	}
}

bool ULakesideRenovationSubsystem::AreShedErrandsDone() const
{
	bool bHasShed = false;
	for (const FErrand& Errand : Errands)
	{
		if (Errand.bShed && !Errand.bPierLamp && !Errand.bLakeHouse2 && !Errand.bWestStudio)
		{
			bHasShed = true;
			if (!Errand.bDone)
			{
				return false;
			}
		}
	}
	return bHasShed;
}

bool ULakesideRenovationSubsystem::AreHomeErrandsDone() const
{
	bool bHasHome = false;
	for (const FErrand& Errand : Errands)
	{
		if (!Errand.bShed && !Errand.bPierLamp && !Errand.bLakeHouse2 && !Errand.bWestStudio)
		{
			bHasHome = true;
			if (!Errand.bDone)
			{
				return false;
			}
		}
	}
	return bHasHome;
}

int32 ULakesideRenovationSubsystem::GetShedRemainingCount() const
{
	int32 Count = 0;
	for (const FErrand& Errand : Errands)
	{
		if (Errand.bShed && !Errand.bPierLamp && !Errand.bLakeHouse2 && !Errand.bWestStudio && !Errand.bDone)
		{
			Count++;
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetHomeRemainingCount() const
{
	int32 Count = 0;
	for (const FErrand& Errand : Errands)
	{
		if (!Errand.bShed && !Errand.bPierLamp && !Errand.bLakeHouse2 && !Errand.bWestStudio && !Errand.bDone)
		{
			Count++;
		}
	}
	return Count;
}

bool ULakesideRenovationSubsystem::ArePierLampsRepaired() const
{
	bool bHasPierLamp = false;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_PierLamp")))
			{
				bHasPierLamp = true;
				if (!Actor->IsRepaired())
				{
					return false;
				}
			}
		}
	}
	return bHasPierLamp;
}

int32 ULakesideRenovationSubsystem::GetPierLampRemainingCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_PierLamp")) && !Actor->IsRepaired())
			{
				Count++;
			}
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetPierLampTotalCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_PierLamp")))
			{
				Count++;
			}
		}
	}
	return Count;
}

bool ULakesideRenovationSubsystem::AreLakeHouse2TargetsDone() const
{
	bool bHasRepair = false;
	bool bHasDirt = false;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_LakeHouse2")))
			{
				bHasRepair = true;
				if (!Actor->IsRepaired())
				{
					return false;
				}
			}
		}
	}
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Dirt_LakeHouse2")))
			{
				bHasDirt = true;
				if (!Actor->IsCleaned())
				{
					return false;
				}
			}
		}
	}
	return bHasRepair && bHasDirt;
}

int32 ULakesideRenovationSubsystem::GetLakeHouse2RepairRemainingCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_LakeHouse2")) && !Actor->IsRepaired())
			{
				Count++;
			}
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetLakeHouse2DirtRemainingCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Dirt_LakeHouse2")) && !Actor->IsCleaned())
			{
				Count++;
			}
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetLakeHouse2RemainingCount() const
{
	return GetLakeHouse2RepairRemainingCount() + GetLakeHouse2DirtRemainingCount();
}

bool ULakesideRenovationSubsystem::AreWestStudioTargetsDone() const
{
	bool bHasRepair = false;
	bool bHasDirt = false;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_WestStudio")))
			{
				bHasRepair = true;
				if (!Actor->IsRepaired())
				{
					return false;
				}
			}
		}
	}
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Dirt_WestStudio")))
			{
				bHasDirt = true;
				if (!Actor->IsCleaned())
				{
					return false;
				}
			}
		}
	}
	return bHasRepair && bHasDirt;
}

int32 ULakesideRenovationSubsystem::GetWestStudioRepairRemainingCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Repair_WestStudio")) && !Actor->IsRepaired())
			{
				Count++;
			}
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetWestStudioDirtRemainingCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			if (Actor->ActorHasTag(TEXT("M3_Dirt_WestStudio")) && !Actor->IsCleaned())
			{
				Count++;
			}
		}
	}
	return Count;
}

int32 ULakesideRenovationSubsystem::GetWestStudioRemainingCount() const
{
	return GetWestStudioRepairRemainingCount() + GetWestStudioDirtRemainingCount();
}

void ULakesideRenovationSubsystem::PersistCompletedTargets()
{
	if (bPersistSuppressedForPreview)
	{
		return;
	}
	ULakesideSaveGameSubsystem* SaveSub = GetSaveSubsystem(GetWorld());
	if (!SaveSub)
	{
		return;
	}

	TArray<FName> Done;
	TMap<FName, bool> RegisteredState;
	const auto AddIfDone = [&Done, &RegisteredState](AActor* Actor, bool bDone)
	{
		if (IsValid(Actor))
		{
			const FName Label(*Actor->GetActorNameOrLabel());
			RegisteredState.Add(Label, bDone);
			if (bDone)
			{
				Done.AddUnique(Label);
			}
		}
	};

	for (const TWeakObjectPtr<ALakesideTrashActor>& Ptr : TrashActors)
	{
		if (ALakesideTrashActor* Actor = Ptr.Get())
		{
			AddIfDone(Actor, Actor->IsCleared());
		}
	}
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			AddIfDone(Actor, Actor->IsCleaned());
		}
	}
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			AddIfDone(Actor, Actor->IsRepaired());
		}
	}
	for (const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr : PaintWallActors)
	{
		if (ALakesidePaintWallActor* Actor = Ptr.Get())
		{
			AddIfDone(Actor, Actor->IsFullyPainted());
		}
	}
	for (const TWeakObjectPtr<ALakesideInstallSlotActor>& Ptr : CarrySlotActors)
	{
		if (ALakesideInstallSlotActor* Actor = Ptr.Get())
		{
			AddIfDone(Actor, Actor->IsOccupied());
		}
	}

	// Keep saved labels whose actor has not registered yet (partial registration
	// must not erase progress), but drop labels of registered incomplete actors.
	for (const FName& SavedLabel : SaveSub->GetCompletedTargets())
	{
		if (!RegisteredState.Contains(SavedLabel))
		{
			Done.AddUnique(SavedLabel);
		}
	}

	TArray<FLakesideSavedWallPaint> WallRecords;
	TSet<FName> RegisteredWalls;
	for (const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr : PaintWallActors)
	{
		if (ALakesidePaintWallActor* Actor = Ptr.Get())
		{
			const FName WallId(*Actor->GetActorNameOrLabel());
			RegisteredWalls.Add(WallId);
			FLakesideSavedWallPaint Record = Actor->CapturePaintState(WallId);
			bool bHasPaint = Record.StripCovered.Contains(true);
			for (float P : Record.StripProgress)
			{
				if (P > 0.001f)
				{
					bHasPaint = true;
					break;
				}
			}
			if (bHasPaint)
			{
				WallRecords.Add(MoveTemp(Record));
			}
		}
	}
	// Keep wall paint records whose actors have not registered yet.
	for (const FLakesideSavedWallPaint& SavedRecord : SaveSub->GetWallPaintRecords())
	{
		if (!RegisteredWalls.Contains(SavedRecord.WallId))
		{
			WallRecords.Add(SavedRecord);
		}
	}

	// Single atomic write covering both completion labels and wall paint states.
	SaveSub->SetCompletedTargets(Done, false);
	SaveSub->SyncWallPaintRecords(WallRecords, false);
	if (SaveSub->SaveToDisk())
	{
		bWallPaintDirty = false;
		if (UWorld* World = GetWorld())
		{
			World->GetTimerManager().ClearTimer(WallPaintSaveTimer);
		}
	}
	else
	{
		// Keep dirty and retry shortly so transient disk locks do not drop paint progress.
		bWallPaintDirty = true;
		UE_LOG(LogLakeside, Warning, TEXT("RenovationSubsystem: wall paint save failed, scheduling retry"));
		if (UWorld* World = GetWorld())
		{
			World->GetTimerManager().SetTimer(WallPaintSaveTimer, this, &ULakesideRenovationSubsystem::FlushWallPaintSave, 1.5f, false);
		}
	}
}

void ULakesideRenovationSubsystem::ScheduleWallPaintSave()
{
	if (bPersistSuppressedForPreview)
	{
		return;
	}
	bWallPaintDirty = true;
	if (UWorld* World = GetWorld())
	{
		// Do not push the timer out on every tick: fires 0.6s after the stroke starts
		// and re-arms periodically while the player keeps holding the roller.
		FTimerManager& Timers = World->GetTimerManager();
		if (!Timers.IsTimerActive(WallPaintSaveTimer))
		{
			Timers.SetTimer(WallPaintSaveTimer, this, &ULakesideRenovationSubsystem::FlushWallPaintSave, 0.6f, false);
		}
	}
}

void ULakesideRenovationSubsystem::FlushWallPaintSave()
{
	if (!bWallPaintDirty)
	{
		return;
	}
	if (bPersistSuppressedForPreview)
	{
		bWallPaintDirty = false;
		return;
	}
	PersistCompletedTargets();
}

void ULakesideRenovationSubsystem::ApplySavedProgressTo(AActor* Actor)
{
	if (!IsValid(Actor))
	{
		return;
	}
	ULakesideSaveGameSubsystem* SaveSub = GetSaveSubsystem(GetWorld());
	if (!SaveSub)
	{
		return;
	}
	const FName Label(*Actor->GetActorNameOrLabel());
	if (ALakesidePaintWallActor* Wall = Cast<ALakesidePaintWallActor>(Actor))
	{
		if (const FLakesideSavedWallPaint* Record = SaveSub->FindWallPaintRecord(Label))
		{
			Wall->RestorePaintState(*Record);
		}
		else if (SaveSub->GetCompletedTargets().Contains(Label))
		{
			// Legacy saves recorded only the completed flag and used sage green after reload.
			const FLinearColor Color = PaintSwatches.IsValidIndex(2) ? PaintSwatches[2].Color : FLinearColor(0.11f, 0.24f, 0.14f, 1.0f);
			Wall->PaintWholeWallInstant(Color, true);
		}
		return;
	}
	if (!SaveSub->GetCompletedTargets().Contains(Label))
	{
		return;
	}

	if (ALakesideTrashActor* Trash = Cast<ALakesideTrashActor>(Actor))
	{
		Trash->SetClearedInstant();
	}
	else if (ALakesideDirtActor* Dirt = Cast<ALakesideDirtActor>(Actor))
	{
		Dirt->SetCleanedInstant(true);
	}
	else if (ALakesideRepairSpotActor* Repair = Cast<ALakesideRepairSpotActor>(Actor))
	{
		Repair->SetRepairedInstant(true);
	}
	else if (ALakesideInstallSlotActor* Slot = Cast<ALakesideInstallSlotActor>(Actor))
	{
		UWorld* World = GetWorld();
		if (World)
		{
			for (TActorIterator<ALakesideCarryItemActor> It(World); It; ++It)
			{
				ALakesideCarryItemActor* Item = *It;
				if (IsValid(Item) && Item->CarryTag == Slot->ExpectedCarryTag)
				{
					Item->SnapInstallToSlot(Slot, true);
					break;
				}
			}
		}
	}
}

void ULakesideRenovationSubsystem::CompleteAllForPreview()
{
	// Preview completion (including the animated trash deposits that notify
	// later) must never be persisted into the player's save slot.
	bPersistSuppressedForPreview = true;
	bDirtChainClearTriggered = true;
	bDirtHintTriggered = false;

	for (const TWeakObjectPtr<ALakesideTrashActor>& Ptr : TrashActors)
	{
		if (ALakesideTrashActor* Actor = Ptr.Get())
		{
			Actor->DepositIntoBin(Actor->GetActorLocation());
		}
	}
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			// Wave 3 and Wave 4 dirt keep their own gates, like the pier
			// lamps below.
			if (!Actor->ActorHasTag(TEXT("M3_Dirt_LakeHouse2")) && !Actor->ActorHasTag(TEXT("M3_Dirt_WestStudio")))
			{
				Actor->SetCleanedInstant(true);
			}
		}
	}
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			// The M3 pier lamps keep their own gate: preview completion of the
			// first job must never silently finish the second commission.
			// The Wave 3 LakeHouse2 repair keeps the third gate the same
			// way, and the Wave 4 WestStudio repair keeps the fourth.
			if (!Actor->ActorHasTag(TEXT("M3_Repair_PierLamp")) && !Actor->ActorHasTag(TEXT("M3_Repair_LakeHouse2")) && !Actor->ActorHasTag(TEXT("M3_Repair_WestStudio")))
			{
				Actor->SetRepairedInstant(true);
			}
		}
	}
	if (PaintSwatches.Num() > 2)
	{
		for (const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr : PaintWallActors)
		{
			if (ALakesidePaintWallActor* Actor = Ptr.Get())
			{
				Actor->PaintWholeWallInstant(PaintSwatches[2].Color, true);
			}
		}
	}
	RefreshAndBroadcastStats();
	UE_LOG(LogLakeside, Log, TEXT("RenovationSubsystem: applied CompleteAllForPreview"));
}

void ULakesideRenovationSubsystem::ResetAllForPreview()
{
	bPersistSuppressedForPreview = false;
	bWallPaintDirty = false;
	if (UWorld* World = GetWorld())
	{
		World->GetTimerManager().ClearTimer(WallPaintSaveTimer);
	}
	bDirtChainClearTriggered = false;
	bDirtHintTriggered = false;

	for (const TWeakObjectPtr<ALakesideTrashActor>& Ptr : TrashActors)
	{
		if (ALakesideTrashActor* Actor = Ptr.Get())
		{
			Actor->ResetTrashState();
		}
	}
	for (const TWeakObjectPtr<ALakesideDirtActor>& Ptr : DirtActors)
	{
		if (ALakesideDirtActor* Actor = Ptr.Get())
		{
			Actor->ResetDirtState();
		}
	}
	for (const TWeakObjectPtr<ALakesideRepairSpotActor>& Ptr : RepairActors)
	{
		if (ALakesideRepairSpotActor* Actor = Ptr.Get())
		{
			Actor->ResetRepairState();
		}
	}
	for (const TWeakObjectPtr<ALakesidePaintWallActor>& Ptr : PaintWallActors)
	{
		if (ALakesidePaintWallActor* Actor = Ptr.Get())
		{
			Actor->ResetWallState();
		}
	}
	for (const TWeakObjectPtr<ALakesideInstallSlotActor>& Ptr : CarrySlotActors)
	{
		if (ALakesideInstallSlotActor* Actor = Ptr.Get())
		{
			Actor->ResetSlotState();
		}
	}
	RefreshAndBroadcastStats();
	UE_LOG(LogLakeside, Log, TEXT("RenovationSubsystem: applied ResetAllForPreview"));
}
