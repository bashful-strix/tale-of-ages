module ToA.Data.Route
  ( Route(..)
  , FoePath(..)
  , FoeCategory(..)
  , JobPath(..)
  , CharacterPath(..)
  , EncounterPath(..)
  , routeCodec
  , _Characters
  , _Encounters
  , _Foes
  , _Jobs
  , _ViewChar
  , _ViewEnc
  ) where

import Prelude hiding ((/))

import Data.Generic.Rep (class Generic)
import Data.Lens.Common (simple)
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Lens.Prism (Prism', prism')
import Data.Maybe (Maybe(..))
import Data.Show.Generic (genericShow)
import Routing.Duplex (RouteDuplex', optional, root, segment)
import Routing.Duplex.Generic (noArgs, sum)
import Routing.Duplex.Generic.Syntax ((/))

import ToA.Data.Icon.Name (Name)
import ToA.Data.Icon.Foe.Job (FoeJob)

data Route
  = Home
  | Foes FoePath
  | Jobs JobPath
  | Characters (Maybe CharacterPath)
  | Encounters (Maybe EncounterPath)

_Foes :: Prism' Route FoePath
_Foes = prism' Foes case _ of
  Foes p -> Just p
  _ -> Nothing

_Jobs :: Prism' Route JobPath
_Jobs = prism' Jobs case _ of
  Jobs p -> Just p
  _ -> Nothing

_Characters :: Prism' Route (Maybe CharacterPath)
_Characters = prism' Characters case _ of
  Characters c -> Just c
  _ -> Nothing

_Encounters :: Prism' Route (Maybe EncounterPath)
_Encounters = prism' Encounters case _ of
  Encounters e -> Just e
  _ -> Nothing

derive instance Eq Route
derive instance Generic Route _

routeCodec :: RouteDuplex' Route
routeCodec = root $ sum
  { "Home": noArgs
  , "Foes": "foes" / foePath
  , "Jobs": "jobs" / jobPath
  , "Characters": "characters" / optional characterPath
  , "Encounters": "encounters" / optional encounterPath
  }

data FoePath
  = NoFoe
  | WithFaction Name
  | WithFoeCategory Name FoeCategory

derive instance Generic FoePath _
derive instance Eq FoePath

foePath :: RouteDuplex' FoePath
foePath = sum
  { "NoFoe": noArgs
  , "WithFaction": name segment
  , "WithFoeCategory": name segment / foeCategory
  }

data FoeCategory
  = Mob
  | Foe
  | Elite
  | Legend

derive instance Generic FoeCategory _
derive instance Eq FoeCategory
instance Show FoeCategory where
  show c = genericShow c

foeCategory :: RouteDuplex' FoeCategory
foeCategory = sum
  { "Foe": "foe" / noArgs
  , "Mob": "mob" / noArgs
  , "Elite": "elite" / noArgs
  , "Legend": "legend" / noArgs
  }

data JobPath
  = NoJob
  | WithClass Name
  | WithSoul Name Name
  | WithJob Name Name Name

derive instance Generic JobPath _
derive instance Eq JobPath

jobPath :: RouteDuplex' JobPath
jobPath = sum
  { "NoJob": noArgs
  , "WithClass": name segment
  , "WithSoul": name segment / name segment
  , "WithJob": name segment / name segment / name segment
  }

name :: RouteDuplex' String -> RouteDuplex' Name
name = simple _Newtype

data CharacterPath
  = EditChar Name
  | CreateChar
  | ViewChar Name
  | CombatChar Name

derive instance Generic CharacterPath _
derive instance Eq CharacterPath

characterPath :: RouteDuplex' CharacterPath
characterPath = sum
  { "EditChar": "edit" / name segment
  , "CreateChar": "create" / noArgs
  , "ViewChar": name segment
  , "CombatChar": "combat" / name segment
  }

_ViewChar :: Prism' CharacterPath Name
_ViewChar = prism' ViewChar case _ of
  ViewChar c -> Just c
  _ -> Nothing

data EncounterPath
  = EditEnc Name
  | CreateEnc
  | ViewEnc Name
  | CombatEnc Name

derive instance Generic EncounterPath _
derive instance Eq EncounterPath

encounterPath :: RouteDuplex' EncounterPath
encounterPath = sum
  { "EditEnc": "edit" / name segment
  , "CreateEnc": "create" / noArgs
  , "ViewEnc": name segment
  , "CombatEnc": "combat" / name segment
  }

_ViewEnc :: Prism' EncounterPath Name
_ViewEnc = prism' ViewEnc case _ of
  ViewEnc c -> Just c
  _ -> Nothing
