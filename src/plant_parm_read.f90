      subroutine plant_parm_read

      !! plants.plt: 58 columns (1-53, avg/ab/bg lignin, class, description), plus pl_class
      !! when codes.bsn event /= 0 (NAM). older 55-column NAM files (no lignin columns) get 0.12 lignin

      use input_file_module
      use maximum_data_module
      use plant_data_module
      use basin_module
      use utils, only : split_line

      implicit none

      external :: search
      integer :: ic = 0                   !none       |plant counter
      character (len=80) :: titldum = ""  !           |title of file
      character (len=80) :: header = ""   !           |header of file
      integer :: eof = 0              !           |end of file
      integer :: imax = 0             !none       |determine max number for array (imax) and total number in file
      integer :: mpl = 0              !           |
      logical :: i_exist              !none       |check to determine if file exists
      character (len=2500) :: line = ""       !   |one plant line
      character (len=50) :: fields(100) = ""  !   |columns of one plant line (older NAM layout)
      integer :: nf = 0               !none       |number of columns in the plant line
      integer :: k = 0                !none       |column counter
      integer :: ios = 0              !none       |read status of the plant line


      eof = 0
      imax = 0
      mpl = 0

      inquire (file=in_parmdb%plants_plt, exist=i_exist)
      if (.not. i_exist .or. in_parmdb%plants_plt == " null") then
        allocate (pldb(0:0))
        allocate (plcp(0:0))
        allocate (pl_class(0:0))
        if (bsn_cc%cswat == 2) allocate (res_part_fracs(0:0))
      else
      do
        open (104,file=in_parmdb%plants_plt)
        read (104,*,iostat=eof) titldum
        if (eof < 0) exit
        read (104,*,iostat=eof) header
        if (eof < 0) exit
          do while (eof == 0)
            read (104,*,iostat=eof) titldum
            if (eof < 0) exit
            imax = imax + 1
          end do
        allocate (pldb(0:imax))
        allocate (plcp(0:imax))
        allocate (pl_class(0:imax))
        if (bsn_cc%cswat == 2) allocate (res_part_fracs(0:imax))

        rewind (104)
        read (104,*,iostat=eof) titldum
        if (eof < 0) exit
        read (104,*,iostat=eof) header
        if (eof < 0) exit

        do ic = 1, imax
          !! read the line as text first so a short line is an error instead of running onto the next plant
          read (104,'(a)',iostat=eof) line
          if (eof < 0) exit
          if (index(line, achar(13)) > 0) line(index(line, achar(13)):) = " "
          if (bsn_cc%nam1 == 0) then
            read (line,*,iostat=ios) pldb(ic)
          else
            read (line,*,iostat=ios) pldb(ic), pl_class(ic)
            !! older 55-column NAM layout - add 0.12 lignin after column 53, class is also pl_class,
            !! columns 28, 50, 52, 53 meant something else so use the defaults
            call split_line (line, fields, nf)
            if (ios /= 0 .and. nf == 55) then
              line = ""
              do k = 1, nf
                line = trim(line) // " " // trim(fields(k))
                if (k == 53) line = trim(line) // " 0.12 0.12 0.12"
              end do
              read (line,*,iostat=ios) pldb(ic)
              pl_class(ic) = pldb(ic)%vclass
              pldb(ic)%lmf_mat = 0.03
              pldb(ic)%rt_depco = 0.2
              pldb(ic)%ero_rsdfac = 0.75
              pldb(ic)%ero_biofac = 0.2
            end if
          end if
          if (ios /= 0) then
            write (9001,*) "ERROR: plants.plt plant ", trim(pldb(ic)%plantnm), " could not be read - 58 columns expected, days_mat and yrs_mat as whole numbers"
            error stop "plants.plt could not be read - 58 columns expected, see diagnostics.out"
          end if
          pldb(ic)%mat_yrs = Max (1, pldb(ic)%mat_yrs)
          if (bsn_cc%cswat == 2) then
            res_part_fracs(ic)%lig_frac_abg = pldb(ic)%lig%lig_frac_abg
            res_part_fracs(ic)%lig_frac_blg = pldb(ic)%lig%lig_frac_blg
            res_part_fracs(ic)%str_frac_abg = res_part_fracs(ic)%lig_frac_abg / .80
            res_part_fracs(ic)%str_frac_blg = res_part_fracs(ic)%lig_frac_blg / .80
            res_part_fracs(ic)%meta_frac_abg = 1.0 - res_part_fracs(ic)%str_frac_abg
            res_part_fracs(ic)%meta_frac_blg = 1.0 - res_part_fracs(ic)%str_frac_blg
          endif
        end do

        exit
      enddo
      endif

      db_mx%plantparm = imax

      close (104)
      return

      end subroutine plant_parm_read
