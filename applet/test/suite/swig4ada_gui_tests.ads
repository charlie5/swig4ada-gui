package swig4ada_GUI_Tests
--
-- Provides a namespace for the tests, and a scratch folder for those which make files.
--
is
   function  scratch_Folder return String;
   --
   -- The full name of a folder which is of this run of the tests alone.

   procedure make_scratch_Folder;
   --
   -- Any contents left by a prior test are removed.

   procedure rid_scratch_Folder;


end swig4ada_GUI_Tests;
