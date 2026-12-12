with
     swig4ada_GUI.Filenames,

     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Bound
--
-- The subprograms which the specs of a binding declare, so as to tell what a change of the
-- interface file gained and lost: fewer warnings need not mean more is bound, as an '%ignore'
-- silences a warning by leaving its function out.
--
is
   type Set is private;
   --
   -- Of the subprograms, how many there are of each name ('json_c.Value.asString'), as an
   -- overload is another of the same name.

   no_Set : constant Set;
   --
   -- That of no run, as before the first.

   function Subprograms_in (Spec : in String) return Set;
   --
   -- Those which the visible part of the Spec declares, the text of one which swig4ada wrote,
   -- named within its package. Its private part has but what the visible part needs, as the
   -- imports of overloads and their renamings.

   function Subprograms_of (Specs : in Filenames.Vector) return Set;
   --
   -- Of the files, by their full names.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when one can not be read.


   type Loss is
      record
         Name : ada.Strings.unbounded.unbounded_String;
         Lost : Positive;                                  -- How many of its overloads,
         Had  : Positive;                                  -- of those which the run before had.
      end record;

   package Loss_Vectors is new ada.Containers.Vectors (Positive, Loss);

   type Change is
      record
         is_Compared : Boolean := False;       -- There was a run before.
         Count       : Natural := 0;           -- The subprograms of a run,
         Gained      : Natural := 0;           -- how many more of a name it has than the run before,
         Lost        : Natural := 0;           -- how many fewer,
         Losses      : Loss_Vectors.Vector;    -- and of which, in the order of their names.
      end record;

   function compared (Now : in Set;   Before : in Set) return Change;

   function Note (the_Change : in Change) return String;
   --
   -- As '1204 subprograms: 14 gained since the run before, and 2 lost, which the messages list',
   -- of which 'lost_Messages' are the list.

   function lost_Messages (the_Change : in Change;   Most : in Positive := 100) return String;
   --
   -- A line for each subprogram which is lost, as 'Lost since the run before: json_c.Value.asString',
   -- with its end, but for the Most of them. A line tells how many more there are.



private

   package count_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);

   type Set is
      record
         is_Known : Boolean := False;
         Counts   : count_Maps.Map;
         Total    : Natural := 0;
      end record;

   no_Set : constant Set := (others => <>);

end swig4ada_GUI.Bound;
