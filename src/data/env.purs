module ToA.Data.Env
  ( Env
  ) where

import Routing.PushState (PushStateInterface)

import ToA.Data.Log (Level)

type Env =
  { logLevel :: Level
  , history :: PushStateInterface
  }
