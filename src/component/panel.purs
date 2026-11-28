module ToA.Component.Panel
  ( tripanel
  ) where

import Halogen.HTML as HD

import ToA.Util.Html (css, hr)

tripanel
  :: ∀ w i
   . Array (HD.HTML w i)
  -> Array (HD.HTML w i)
  -> Array (HD.HTML w i)
  -> HD.HTML w i
tripanel side a b =
  HD.div
    [ css
        [ "flex"
        , "flex-col"
        , "sm:flex-row"
        , "h-full"
        , "w-full"
        , "overflow-hidden"
        , "gap-x-4"
        , "gap-y-2"
        ]
    ]
    [ HD.div
        [ css
            [ "flex"
            , "flex-1"
            , "flex-col"
            , "sm:min-w-48"
            , "sm:max-w-56"
            , "overflow-y-auto"
            , "gap-2"
            , "border-b"
            , "sm:border-none"
            ]
        ]
        side

    , HD.div
        [ css [ "flex", "flex-3", "overflow-y-auto", "gap-x-4", "gap-y-2" ] ]
        [ HD.div
            [ css
                [ "flex"
                , "flex-col"
                , "lg:flex-row"
                , "grow"
                , "gap-x-4"
                , "gap-y-2"
                ]
            ]
            [ HD.div
                [ css
                    [ "flex-1"
                    , "flex"
                    , "flex-col"
                    , "lg:overflow-y-auto"
                    , "gap-x-4"
                    , "gap-y-2"
                    ]
                ]
                a

            , HD.div [ css [ "lg:hidden" ] ] [ hr ]

            , HD.div
                [ css
                    [ "flex-2"
                    , "lg:overflow-y-auto"
                    , "gap-x-2"
                    , "gap-y-6"
                    ]
                ]
                b
            ]
        ]
    ]
