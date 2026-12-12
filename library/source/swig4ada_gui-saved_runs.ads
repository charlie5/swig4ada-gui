with
     swig4ada_GUI.Bound,
     swig4ada_GUI.Message;


package swig4ada_GUI.saved_Runs
--
-- Remembers, from one session of the GUI to the next, the warnings of the latest run of
-- swig4ada on each interface file which succeeded, and the subprograms of the specs which it
-- wrote, so that the first run of a session is compared with them.
--
-- They are kept in 'swig4ada_gui/runs', in the user's cache folder ($XDG_CACHE_HOME, else
-- '~/.cache'): of each interface file, a file of its warnings and one of its subprograms,
-- named after a hash of its name. Each begins with a line of the name, so that another file
-- of the same hash is not taken for it, and then has a line for each warning or subprogram:
-- how many there are, a tab and its key or name.
--
is
   function  Warnings     (of_File : in String) return Message.Tally;
   --
   -- no_Tally where none are remembered.

   procedure Warnings_are (Now : in Message.Tally;   for_File : in String);
   --
   -- Those of no_Tally are forgotten.


   function  Subprograms     (of_File : in String) return Bound.Set;
   --
   -- no_Set where none are remembered.

   procedure Subprograms_are (Now : in Bound.Set;   for_File : in String);
   --
   -- Those of no_Set are forgotten.


   -- A file is named as the window names it, by its absolute name, which may be a link. Each
   -- raises the exceptions of ada.IO_Exceptions where the runs can not be read or written.


end swig4ada_GUI.saved_Runs;
